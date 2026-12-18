# frozen_string_literal: true

# Only native audit events attached by an explicit recording receipt/origin are
# selected. The current native scopes apply before both pagination and counts.
class JrcContactCenter::RecordingActionTimelineEvents
  def initialize(account:, member:, record:, call:, page:)
    @account = account
    @member = member
    @record = record
    @call = call
    @page = page
    @context = { account: account, account_user: member, user: member.user }
    @target = JrcContactCenter::RecordingActionTimelineTarget.new(account: account, member: member)
  end

  def call(source)
    case source
    when 'tasks' then tasks
    when 'tickets' then tickets
    when 'relationship' then relationship
    else raise ArgumentError
    end
  end

  private

  def page(rows, &)
    total = rows.count
    items = rows.order(created_at: :desc, id: :desc).offset((@page - 1) * 20).limit(20).map(&)
    { items: items, meta: { page: @page, per_page: 20, total: total, pages: (total / 20.0).ceil } }
  end

  def event(row, prefix, type, native, details)
    { id: "#{prefix}:#{row.id}", event_type: type, native_event: native, occurred_at: row.created_at.iso8601(6),
      actor: details.fetch(:actor), correlation_id: details.fetch(:correlation), target: nil, current: nil }
  end

  def actor(id, kind: 'user')
    return { kind: 'unknown', id: nil, name: nil } unless id && kind == 'user'

    { kind: 'user', id: id.to_s, name: @account.users.find_by(id: id)&.name }
  end

  def origins
    @origins ||= JrcContactCenter::RecordingActionTimelineOrigins.new(account: @account, member: @member, call: @call).call
  end

  def typed_targets(type)
    JrcContactCenter::EndingDestinationExecution.where(account: @account, origin_id: origins.select(:id), target_type: type).select(:target_id)
  end

  def task_scope
    allowed = %w[projects.project.view projects.task.view].all? do |capability|
      JrcProjects::Authorization.allowed?(account_user: @member, capability: capability)
    end
    raise Pundit::NotAuthorizedError unless allowed

    links = JrcContactCenter::RecordingTaskLink.where(account: @account, recording: @record, call_session: @call)
    links = JrcContactCenter::RecordingTaskScope.new(context: @context, relation: links).call
    rows = JrcProjects::Task.where(account: @account, project_id: JrcOperations::Access.projects(@member).select(:id))
    legacy = JrcContactCenter::EndingActionExecution.where(account: @account, origin_id: origins.select(:id), destination_kind: 'project_task')
    rows.where(id: links.select(:task_id)).or(rows.where(id: legacy.select(:target_id)))
        .or(rows.where(id: typed_targets('JrcProjects::Task')))
  end

  def tasks
    records = task_scope
    rows = JrcProjects::AuditEvent.where(account: @account, auditable_type: 'JrcProjects::Task', auditable_id: records.select(:id))
    page(project_audit_scope(rows)) do |row|
      task = records.find(row.auditable_id)
      target = { kind: 'project_task', id: task.id.to_s, project_id: task.project_id.to_s }
      event(row, 'task', task_event(row), row.action, actor: actor(row.actor_id), correlation: row.correlation_id).merge(@target.call(target))
    end
  end

  def project_audit_scope(rows)
    # Mirror ProjectSerializer's independent ticket-origin visibility check;
    # never emit raw before/after snapshots, even when an event is readable.
    tickets = JrcOperations::Access.tickets(@member).reselect('jrc_service_desk_tickets.id::text').reorder(nil).to_sql
    %w[before_data after_data].each do |column|
      ["#{column} ->> 'ticket_id'", "#{column} -> 'origin' ->> 'ticket_id'"].each do |value|
        rows = rows.where("(#{value}) IS NULL OR (#{value}) IN (#{tickets})")
      end
    end
    rows
  end

  def task_event(row)
    return 'task_created' if row.action == 'projects.task.created'

    before = row.before_data || {}
    after = row.after_data || {}
    return 'task_completed' if completed_task?(before, after)
    return 'task_reassigned' if reassigned_task?(before, after)

    { 'projects.task.updated' => 'task_updated', 'projects.task.moved' => 'task_moved' }.fetch(row.action, 'task_event')
  end

  def completed_task?(before, after)
    before.key?('status') && after['status'] == 'completed' && before['status'] != 'completed'
  end

  def reassigned_task?(before, after)
    before.key?('assignee_id') && after.key?('assignee_id') && before['assignee_id'] != after['assignee_id']
  end

  def ticket_scope
    receipts = JrcContactCenter::RecordingTicketOrigins.new(account: @account, member: @member).ticket_ids(@record, @call)
    rows = JrcServiceDesk::TicketPolicy::Scope.new(@context, JrcServiceDesk::Ticket).resolve_for('history_view')
    rows.where(id: receipts)
  end

  def tickets
    Pundit.authorize(@context, JrcServiceDesk::TicketEvent, :index?)
    rows = JrcServiceDesk::TicketEventPolicy::Scope.new(@context, JrcServiceDesk::TicketEvent).resolve
                                                   .where(ticket_id: ticket_scope.select(:id))
    presenter = JrcServiceDesk::Presenter.new(user_context: @context, read_only: true)
    page(rows) do |row|
      data = presenter.related(row, 'events')
      author = data[:author] ? data[:author].merge(kind: 'account_user') : actor(nil)
      target = { kind: 'service_desk_ticket', id: row.ticket_id.to_s }
      event(row, 'ticket', 'ticket_event', row.event_type, actor: author, correlation: row.correlation_id).merge(@target.call(target))
    end
  end

  def relationship_sources
    context = JrcRelationship::Context.new(@member)
    visibility = JrcCustomers::Visibility.new(account: @account, user: @member.user, account_user: @member)
    raise Pundit::NotAuthorizedError unless visibility.crm?

    origin = { control_desk_recording_origin: { schema_version: 1, account_id: @account.id,
                                                recording_id: @record.id, call_session_id: @call.id } }
    actions = context.records(JrcRelationship::Action).where('metadata @> ?::jsonb', origin.to_json)
    activities = visibility.crm(@account.jrc_crm_activities, owner: :user_id).where(id: actions.select(:activity_id))
    { 'JrcRelationship::Action' => actions, 'JrcCrm::Activity' => activities }
  end

  def relationship
    sources = relationship_sources
    base = JrcCrm::AuditEvent.where(account: @account)
    rows = sources.map { |type, records| base.where(resource_type: type, resource_id: records.select(:id)) }.reduce(&:or)
    page(rows) do |row|
      record = sources.fetch(row.resource_type).find(row.resource_id)
      kind = row.resource_type == 'JrcRelationship::Action' ? 'relationship_action' : 'crm_activity'
      target = { kind: kind, id: record.id.to_s }
      author = actor(row.actor_id, kind: row.actor_type == 'User' ? 'user' : 'unknown')
      data = event(row, 'relationship', 'relationship_event', relationship_event(row),
                   actor: author, correlation: relationship_correlation(row))
      data.merge(@target.call(target))
    end
  end

  def relationship_correlation(row)
    return nil unless %w[control_desk_activity_created control_desk_activity_reused].include?(row.metadata&.fetch('action', nil))

    return nil unless relationship_origin?(row.to_value)

    key = row.to_value['control_desk_request_id']
    key if key.is_a?(String) && key.match?(/\A[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\z/)
  end

  def relationship_origin?(origin)
    return false unless origin.is_a?(Hash)

    expected = { 'schema_version' => 1, 'account_id' => @account.id, 'recording_id' => @record.id, 'call_session_id' => @call.id }
    expected.all? { |key, value| origin[key] == value }
  end

  def relationship_event(row)
    action = row.metadata&.fetch('action', nil)
    names = %w[created updated responsibility_transferred activity_created
               control_desk_activity_created control_desk_activity_reused agenda_projected]
    names.include?(action) ? "#{row.event_type}.#{action}" : row.event_type
  end
end
