# frozen_string_literal: true

class JrcContactCenter::SupervisedAgents
  def initialize(account:, supervisor:)
    @account = account
    @supervisor = supervisor
  end

  def relation
    supervisor = current_supervisor
    return @account.account_users.none unless supervisor

    access = JrcContactCenter::AccessScope.new(
      user_context: { account: @account, user: supervisor.user, account_user: supervisor }
    )
    return @account.account_users.none unless access.policy.supervise?

    queues = active_memberships.where(account_user: supervisor, role: 'supervisor')
                               .where(queue_id: access.queues.select(:id)).select(:queue_id)
    agents = active_memberships.where(queue_id: queues, role: 'agent').select(:account_user_id)
    @account.account_users.where(id: agents)
  end

  private

  def current_supervisor
    member = @account.account_users.find_by(id: @supervisor.id, user_id: @supervisor.user_id)
    member if member&.user&.active_for_authentication?
  end

  def active_memberships
    now = Time.current
    JrcContactCenter::QueueMembership.where(account: @account, active: true)
                                     .joins(queue: :unit)
                                     .where(jrc_contact_center_queues: { account_id: @account.id, status: 'active' },
                                            jrc_contact_center_units: { account_id: @account.id, status: 'active' })
                                     .where('jrc_contact_center_queue_memberships.starts_at IS NULL OR ' \
                                            'jrc_contact_center_queue_memberships.starts_at <= ?', now)
                                     .where('jrc_contact_center_queue_memberships.ends_at IS NULL OR ' \
                                            'jrc_contact_center_queue_memberships.ends_at > ?', now)
                                     .where('jrc_contact_center_queues.active_from IS NULL OR jrc_contact_center_queues.active_from <= ?', now)
                                     .where('jrc_contact_center_queues.active_until IS NULL OR jrc_contact_center_queues.active_until > ?', now)
  end
end
