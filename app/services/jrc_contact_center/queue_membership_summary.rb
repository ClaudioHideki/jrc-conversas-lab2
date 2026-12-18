# frozen_string_literal: true

# Current local assignments only. Counts do not attest individual eligibility,
# agent presence, active queue capacity or provider-confirmed distribution.
class JrcContactCenter::QueueMembershipSummary
  def initialize(access:, at: Time.current)
    @access = access
    @at = at
  end

  def call(ids)
    return {} unless @access.policy.configure?

    queue_ids = @access.queues.where(id: ids).pluck(:id)
    memberships = active_memberships(queue_ids)
    participants = memberships.where(role: 'agent').group(:queue_id).count
    supervisors = memberships.where("role = 'supervisor' OR settings @> ?", { supervises: true }.to_json).group(:queue_id).count
    queue_ids.index_with do |id|
      { 'local_participation_count' => participants.fetch(id, 0), 'local_supervision_count' => supervisors.fetch(id, 0) }
    end
  end

  private

  def active_memberships(queue_ids)
    JrcContactCenter::QueueMembership.where(account: @access.account, queue_id: queue_ids, active: true)
                                     .where('starts_at IS NULL OR starts_at <= ?', @at)
                                     .where('ends_at IS NULL OR ends_at > ?', @at)
  end
end
