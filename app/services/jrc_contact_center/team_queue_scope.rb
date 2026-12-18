# frozen_string_literal: true

# Corporate coverage comes from explicit native TeamScopes, never overlapping members.
class JrcContactCenter::TeamQueueScope
  def initialize(account:, team:)
    @account = account
    @team = team
  end

  def reason(queue)
    return 'foreign_scope' unless @team.account_id == @account.id && queue.account_id == @account.id
    return 'inactive_team' unless JrcContactCenter::TeamState.source_active?(account: @account, team_id: @team.id)
    return 'inactive_queue' unless active_queue?(queue)
    return 'incompatible_scope' unless covered?(queue.unit)

    nil
  end

  # Same eligibility as reason, bounded to an already authorized queue relation.
  def eligible_queue_ids(relation, unit:)
    valid = @team.account_id == @account.id && unit.account_id == @account.id && unit.status == 'active'
    return [] unless valid && JrcContactCenter::TeamState.source_active?(account: @account, team_id: @team.id) && covered?(unit)

    now = Time.current
    relation.where(account_id: @account.id, unit_id: unit.id, status: 'active')
            .where('active_from IS NULL OR active_from <= ?', now)
            .where('active_until IS NULL OR active_until > ?', now).order(:id).pluck(:id)
  end

  private

  def active_queue?(queue)
    now = Time.current
    queue.status == 'active' && queue.unit.status == 'active' &&
      (!queue.active_from || queue.active_from <= now) && (!queue.active_until || queue.active_until > now)
  end

  def covered?(unit)
    scopes = JrcCrm::TeamScope.active.where(account: @account, team: @team).includes(:company, :business_unit).to_a
    return false unless scopes.all?(&:valid?)
    return true if scopes.any? { |row| row.scope == 'GROUP' }
    return !@account.jrc_crm_business_units.where.not(company_id: nil).exists? if scopes.empty?

    company_id, unit_id = corporate_ids(unit)
    scopes.any? { |row| row.covers?(company_id: company_id, business_unit_id: unit_id) }
  end

  def corporate_ids(unit)
    settings = unit.settings
    source = JrcApprovals::Authorization.scope!(
      @account, settings['issuer_company_id'].presence, settings['business_unit_id'].presence
    )
    return [source.company_id, source.id] if source.is_a?(JrcCrm::BusinessUnit)

    [source&.id, nil]
  rescue ActiveRecord::RecordNotFound, JrcApprovals::Error
    [nil, nil]
  end
end
