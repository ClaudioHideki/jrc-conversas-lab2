# frozen_string_literal: true

# A bounded contextual projection of native teams and Cadastro Mestre companies, never a new catalogue.
class JrcContactCenter::RecordingPolicyCatalog
  def initialize(unit:, context:)
    @unit = unit
    @context = context
    @account = context.fetch(:account)
    @access = JrcContactCenter::AccessScope.new(user_context: context)
    raise Pundit::NotAuthorizedError unless @access.policy.configure?
    raise ActiveRecord::RecordNotFound unless unit.account_id == @account.id

    @access.units.find(unit.id)
  end

  def call(category:, query:, page:)
    validate!(category, query, page)
    relation = category == 'team_ids' ? teams(query) : company_catalog.search(query)
    total = relation.count
    rows = relation.offset((page.to_i - 1) * 20).limit(20).map { |record| present(record, category) }
    { unit_id: @unit.id.to_s, category: category, items: rows,
      meta: { total: total, page: page.to_i, per_page: 20, pages: (total.to_f / 20).ceil } }
  end

  private

  def validate!(category, query, page)
    raise ArgumentError unless %w[team_ids company_ids].include?(category)
    raise ArgumentError unless valid_query?(query)
    raise ArgumentError unless valid_page?(page)
  end

  def valid_query?(value)
    value.is_a?(String) && value.valid_encoding? && value.length <= 100 && value.exclude?("\0")
  end

  def valid_page?(value)
    value.is_a?(String) && value.match?(/\A[1-9][0-9]{0,5}\z/)
  end

  def company_catalog
    @company_catalog ||= JrcContactCenter::RecordingPolicyCompanies.new(context: @context)
  end

  def queues
    @access.queues.where(unit_id: @unit.id)
  end

  def teams(query)
    ids = JrcContactCenter::TeamQueueLink.where(account: @account, queue_id: queues.select(:id)).select(:team_id)
    relation = @account.teams.where(id: ids).order(:name, :id)
    query.present? ? relation.where('teams.name ILIKE ?', "%#{ActiveRecord::Base.sanitize_sql_like(query)}%") : relation
  end

  def present(record, category)
    reason = category == 'team_ids' ? team_reason(record) : nil
    { id: record.id.to_s, name: record.name, unit_id: @unit.id.to_s, eligible: reason.nil?, reason: reason }
  end

  def team_reason(team)
    links = JrcContactCenter::TeamQueueLink.where(account: @account, team: team).select(:queue_id)
    now = Time.current
    queue = queues.where(id: links, status: 'active')
                  .where('active_from IS NULL OR active_from <= ?', now)
                  .where('active_until IS NULL OR active_until > ?', now).includes(:unit).first
    queue ? JrcContactCenter::TeamQueueScope.new(account: @account, team: team).reason(queue) : 'no_active_queue_link'
  end
end
