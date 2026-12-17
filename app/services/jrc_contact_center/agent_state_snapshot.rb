# frozen_string_literal: true

class JrcContactCenter::AgentStateSnapshot
  TERMINAL_LEG_STATES = %w[transferred ended failed].freeze

  def initialize(account_user:, adapter: nil)
    @member = account_user
    @account = account_user.account
    @adapter = adapter || JrcContactCenter::Providers::JrcPabxAdapter.new(account: @account)
  end

  def current
    @current ||= JrcContactCenter::AgentStateEvent.where(account: @account, account_user: @member)
                                                  .order(started_at: :desc, id: :desc).first
  end

  def version
    current&.id.to_s.presence || '0'
  end

  def active_call?
    JrcContactCenter::CallLeg.where(account: @account, account_user: @member).where.not(status: TERMINAL_LEG_STATES)
                             .joins(:call_session).merge(JrcContactCenter::CallSession.where.not(status: %w[ended failed])).exists?
  end

  def operational_state
    return 'in_call' if active_call?
    return 'acw' if pending_qualifications.exists?

    current&.state
  end

  def memberships
    now = Time.current
    JrcContactCenter::QueueMembership.where(account: @account, account_user: @member, active: true, role: 'agent')
                                     .where(queue_id: operational_queue_ids)
                                     .joins(queue: :unit).where(jrc_contact_center_queues: { status: 'active' },
                                                                jrc_contact_center_units: { status: 'active' })
                                     .where('starts_at IS NULL OR starts_at <= ?', now)
                                     .where('ends_at IS NULL OR ends_at > ?', now)
                                     .where('jrc_contact_center_queues.active_from IS NULL OR jrc_contact_center_queues.active_from <= ?', now)
                                     .where('jrc_contact_center_queues.active_until IS NULL OR jrc_contact_center_queues.active_until > ?', now)
  end

  def call
    reason = eligibility_reason
    state_payload.merge(
      eligible: reason.nil?, eligibility_reason: reason,
      eligible_queue_ids: reason.nil? ? [current.queue_id.to_s] : [],
      queues: memberships.includes(:queue).map { |membership| { id: membership.queue_id.to_s, name: membership.queue.name } },
      pending_qualifications: pending_qualification_states
    )
  end

  # Private operator configuration belongs only in authenticated self responses.
  # SupervisorSnapshot reuses #call and must not inherit another member's catalog.
  def operator_payload
    catalog = pause_catalog_options
    payload = call.merge(pause_catalog: catalog, pause_definition: pause_definition)
    if catalog
      payload[:can_defer_pause] = active_call? || pending_qualifications.exists?
      payload[:pause_request_revision] = JrcContactCenter::DeferredPauseRevision.token(account: @account, member: @member)
      request = JrcContactCenter::DeferredPauseProjection.new(account: @account, member: @member).call(deferred_pause_request)
      payload[:deferred_pause_request] = request if request
    end
    payload
  end

  private

  def deferred_pause_request
    @deferred_pause_request ||= JrcContactCenter::DeferredPauseRequest.active.find_by(account: @account, account_user: @member)
  end

  # Manual answers are recovered only through the currently authorized attendance API.
  def pending_qualification_states
    pending_qualifications.includes(account_user: :user).map do |record|
      record.operational_payload.merge('reason_code' => nil, 'outcome_code' => nil, 'notes' => nil)
    end
  end

  def pause_catalog_options
    context = { account: @account, account_user: @member, user: @member.user }
    return unless JrcContactCenter::ModulePolicy.new(context, :contact_center).operate?

    JrcContactCenter::PauseCatalog.new(account: @account).options(member: @member, memberships: memberships)
  end

  def pause_definition
    JrcContactCenter::PauseDefinitionSnapshot.call(event: current, member: @member, memberships: memberships)
  end

  def operational_queue_ids
    units = JrcContactCenter::OrganizationalScope.new(account: @account, account_user: @member).units.select(:id)
    JrcContactCenter::Queue.where(account: @account, unit_id: units).select(:id)
  end

  def pending_qualifications
    @pending_qualifications ||= JrcContactCenter::Qualification.pending.where(account: @account, account_user: @member).order(:started_at)
  end

  def state_payload
    {
      account_user_id: @member.id.to_s, state: pending_qualifications.exists? ? 'acw' : current&.state || 'offline', state_version: version,
      reason_code: current&.reason_code, started_at: current&.started_at, source: current&.source,
      provider_confirmed: provider_confirmed?, logged_in: current.present? && %w[offline unavailable].exclude?(current.state)
    }
  end

  def provider_confirmed?
    return false if pending_qualifications.exists?

    current&.source == @adapter.provider_key && current.metadata['provider_confirmed'] == true
  end

  def eligibility_reason
    context = { account: @account, account_user: @member, user: @member.user }
    return 'access_revoked' unless JrcContactCenter::ModulePolicy.new(context, :contact_center).operate?

    waiting = pending_work_reason
    return waiting if waiting
    return 'agent_not_available' unless current&.state == 'available'
    return 'call_active' if active_call?
    return 'queue_membership_missing' unless memberships.exists?

    provider_eligibility_reason
  end

  def pending_work_reason
    return 'tabulation_pending' if pending_qualifications.exists?

    record = deferred_pause_request
    return unless record
    return if JrcContactCenter::PauseApprovalReview.exists?(account: @account, deferred_pause_request_id: record.id)

    'pause_pending'
  end

  def provider_eligibility_reason
    return 'provider_pending' unless %w[agent_states acd_queues].all? { |key| @adapter.capabilities[key] == 'available' }
    return 'provider_unconfirmed' unless provider_confirmed?
    return 'queue_login_unconfirmed' unless current.queue_id && memberships.exists?(queue_id: current.queue_id)

    nil
  end
end
