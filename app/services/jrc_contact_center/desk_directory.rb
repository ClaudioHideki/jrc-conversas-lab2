# frozen_string_literal: true

# Read projections for the Control Desk. No operational credentials, customer
# records, scripts, media, recording metadata or routing conditions are returned.
class JrcContactCenter::DeskDirectory
  DraftList = Struct.new(:relation)
  SECTIONS = %w[numbers queues general hours ivr distribution audio closures pauses recordings].freeze

  def initialize(context:, params:)
    @context = context
    @account = context.fetch(:account)
    @member = context.fetch(:account_user)
    @scope = JrcContactCenter::OrganizationalScope.new(account: @account, account_user: @member)
    @params = params
    @page = params.fetch(:page, 1).to_i.clamp(1, 1_000_000)
    @size = params.fetch(:per_page, 20).to_i.clamp(1, 100)
    @query = params[:q].to_s.strip.first(100)
  end

  def call
    case @params[:id]
    when 'queues', 'numbers' then directory(queues) { |row| row.slice(:id, :name, :code, :status) }
    when 'general' then directory(units) { |row| row.slice(:id, :name, :code, :status) }
    when 'hours' then directory(units) { |unit| calendars(unit) }
    when 'recordings' then directory(units) { |unit| recording_policy(unit) }
    when 'ivr' then ivr
    when 'distribution' then routing
    when 'audio' then folders
    when 'pauses' then pauses
    when 'closures' then reasons
    else raise ActiveRecord::RecordNotFound
    end
  end

  private

  def units
    @units ||= @scope.units
  end

  def queues
    JrcContactCenter::Queue.where(account: @account, unit_id: units.select(:id))
  end

  def directory(relation, field = :name, &)
    unless @query.empty?
      column = relation.klass.arel_table[field]
      relation = relation.where(column.matches("%#{ActiveRecord::Base.sanitize_sql_like(@query)}%"))
    end
    total = relation.count
    rows = relation.order(field, :id).offset((@page - 1) * @size).limit(@size)
    page(rows.map(&), total)
  end

  def page(items, total)
    { items: items, meta: { page: @page, per_page: @size, total: total, pages: (total.to_f / @size).ceil } }
  end

  def calendars(unit)
    entries = JrcContactCenter::CalendarCatalogState.new(unit: unit).call.fetch('entries')
    unit.slice(:id, :name, :code).merge(calendars: entries.map { |row| row.dig('definition', 'name') })
  end

  def recording_policy(unit)
    present = JrcContactCenter::RecordingPolicyDraft.stored(unit).present?
    unit.slice(:id, :name, :code).merge(policy_draft: present)
  end

  def ivr
    scope = DraftList.new(JrcContactCenter::IvrDraftAccess.scoped_drafts(@context, units))
    result = JrcContactCenter::IvrDraftQuery.new(scope: scope, params: @params.slice(:page, :per_page, :q)).call
    items = result[:rows].map { |row| { id: row.id.to_s, name: row['draft_name'], version: row['draft_revision'] } }
    { items: items, meta: result[:meta] }
  end

  def routing
    rules = @scope.records(JrcContactCenter::RoutingRule.where(account: @account),
                           unit_column: :target_unit_id, queue_column: :target_queue_id)
    directory(rules, :rule_key) { |rule| { id: rule.id, name: rule.rule_key, version: rule.version } }
  end

  def folders
    relation = JrcContactCenter::AudioFolder.where(account: @account, unit_id: units.select(:id)).includes(:unit)
    directory(relation) { |row| { id: row.id, name: row.name, description: row.unit.name } }
  end

  def pauses
    entries = JrcContactCenter::PauseCatalog.new(account: @account).call.fetch('entries')
    ids = units.pluck(:id)
    catalog(entries.select { |row| JrcContactCenter::PauseReasonDefinition.applicable?(row, member: @member, unit_ids: ids) })
  end

  def reasons
    entries = JrcContactCenter::AcwEndingReasons.new(account: @account).call.fetch('entries')
    return catalog(entries) unless @scope.restricted?

    authorized = queues.pluck(:id).map(&:to_s)
    rules = JrcContactCenter::AcwScopedRules.new(account: @account).call
    codes = rules.filter_map do |rule|
      rule['reason_code'] if rule['scope'] == 'queue' && authorized.include?(rule['scope_id'])
    end
    catalog(entries.select { |row| codes.include?(row['code']) })
  end

  def catalog(entries)
    rows = entries.select { |row| row.fetch('name').downcase.include?(@query.downcase) }
    items = rows.slice((@page - 1) * @size, @size) || []
    page(items.map { |row| { id: row['code'], name: row['name'], code: row['code'], status: row['active'] ? 'active' : 'inactive' } }, rows.size)
  end
end
