# frozen_string_literal: true

class JrcContactCenter::SupervisedAgents
  def initialize(account:, supervisor:)
    @account = account
    @supervisor = supervisor
  end

  def relation
    queues = active_memberships.where(account_user: @supervisor, role: 'supervisor').select(:queue_id)
    agents = active_memberships.where(queue_id: queues, role: 'agent').select(:account_user_id)
    @account.account_users.where(id: agents)
  end

  private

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
