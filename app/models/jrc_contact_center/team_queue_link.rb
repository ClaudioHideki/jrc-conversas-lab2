# frozen_string_literal: true

# A link organizes existing resources; it never enrolls a team member in a queue.
class JrcContactCenter::TeamQueueLink < JrcContactCenter::ApplicationRecord
  include JrcContactCenter::AdministrativeAuditable

  belongs_to :team, inverse_of: :jrc_contact_center_queue_links
  belongs_to :queue, class_name: 'JrcContactCenter::Queue', inverse_of: :team_links
  attr_readonly :account_id, :team_id, :queue_id

  validates :queue_id, uniqueness: { scope: :team_id }
  validate :same_account

  private

  def same_account
    errors.add(:team, :invalid) unless team&.account_id == account_id
    errors.add(:queue, :invalid) unless queue&.account_id == account_id
  end
end
