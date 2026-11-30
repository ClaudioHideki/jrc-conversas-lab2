# frozen_string_literal: true

class JrcContactCenter::TeamQueueLinks
  def initialize(context:)
    @context = context
    @account = context.fetch(:account)
    @actor = context.fetch(:account_user)
    @authority = JrcContactCenter::AccessAuthorization.new(context: context)
  end

  def authorize!
    @account.reload
    @actor&.reload
    @authority.authorize!
    raise Pundit::NotAuthorizedError unless access.policy.configure?
  end

  def team(id)
    authorize!
    @account.teams.find(id)
  end

  def present(record)
    authorize!
    raise ActiveRecord::RecordNotFound unless record.account_id == @account.id

    rows = links(record).includes(queue: :unit).map { |link| queue_state(record, link.queue).merge(link_id: link.id.to_s) }
    { id: record.id.to_s, name: record.name, revision: revision(record), queues: rows,
      active: JrcContactCenter::TeamState.source_active?(account: @account, team_id: record.id) }
  end

  def candidates(record)
    authorize!
    raise ActiveRecord::RecordNotFound unless record.account_id == @account.id

    access.queues.includes(:unit).order(:name, :id)
  end

  def queue_state(record, queue)
    reason = JrcContactCenter::TeamQueueScope.new(account: @account, team: record).reason(queue)
    { id: queue.id.to_s, name: queue.name, unit_id: queue.unit_id.to_s, unit_name: queue.unit.name,
      service_kind: queue.service_kind, strategy: queue.strategy, status: queue.status, eligible: reason.nil?, reason: reason }
  end

  def update!(id:, queue_ids:, expected:)
    ids = validated_ids(queue_ids)
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @actor) do
      record = team(id)
      JrcContactCenter::ConfigurationRevision.check_token!(revision(record), expected)
      validate_selection!(record, ids)
      links(record).where.not(queue_id: ids).to_a.each(&:destroy!)
      existing = links(record).pluck(:queue_id)
      (ids - existing).each { |queue_id| JrcContactCenter::TeamQueueLink.create!(account: @account, team: record, queue_id: queue_id) }
      present(record)
    end
  end

  def append_summaries(payload)
    authorize!
    counts = JrcContactCenter::TeamQueueLink.where(account: @account, team_id: payload.fetch(:items).pluck(:id),
                                                   queue_id: access.queues.select(:id)).group(:team_id).count
    payload.fetch(:items).each { |row| row[:linked_queue_count] = counts.fetch(row.fetch(:id), 0) }
    payload
  end

  private

  def access
    JrcContactCenter::AccessScope.new(user_context: @context)
  end

  def links(record)
    JrcContactCenter::TeamQueueLink.where(account: @account, team: record).order(:queue_id)
  end

  def revision(record)
    scopes = JrcCrm::TeamScope.where(account: @account, team: record).order(:id).map(&:attributes)
    assignments = links(record).map(&:attributes)
    # Include candidates: a new link must be reviewed against the same queue/unit context.
    queues = access.queues.includes(:unit).order(:id)
    resources = queues.map { |queue| [queue.attributes, queue.unit.attributes] }
    JrcContactCenter::ConfigurationRevision.content_token(
      [@authority.revision(record, @authority.grant_for(record)), scopes, assignments, resources]
    )
  end

  def validate_selection!(record, ids)
    queues = access.queues.where(id: ids).includes(:unit).to_a
    raise ActiveRecord::RecordNotFound unless queues.map(&:id).sort == ids.sort

    scope = JrcContactCenter::TeamQueueScope.new(account: @account, team: record)
    raise JrcContactCenter::OperationError, 'ineligible_team_queue' if queues.any? { |queue| scope.reason(queue) }
  end

  def validated_ids(values)
    invalid! unless values.is_a?(Array) && values.length <= 128

    ids = values.map { |value| queue_identifier(value) }
    invalid! unless ids.uniq.length == ids.length
    ids.sort
  end

  def queue_identifier(value)
    valid = value.is_a?(Integer) || valid_identifier_text?(value)
    invalid! unless valid && value.to_i.positive? && value.to_i.bit_length <= 63

    value.to_i
  end

  def valid_identifier_text?(value)
    value.is_a?(String) && value.valid_encoding? && value.match?(/\A[1-9][0-9]{0,18}\z/)
  end

  def invalid!
    raise JrcContactCenter::OperationError, 'invalid_team_queue_links'
  end
end
