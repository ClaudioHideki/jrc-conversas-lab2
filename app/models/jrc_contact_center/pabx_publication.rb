# frozen_string_literal: true

# A durable send reservation survives a lost HTTP response or a worker exit.
class JrcContactCenter::PabxPublication < JrcContactCenter::ApplicationRecord
  include JrcContactCenter::AdministrativeAuditable

  RESOURCES = (JrcContactCenter::PabxEntry::RESOURCES + ['queues']).freeze
  UNRESOLVED = %w[sending uncertain accepted].freeze
  belongs_to :unit, class_name: 'JrcContactCenter::Unit'
  encrypts :plan
  self.filter_attributes += [:plan, :revision]

  validates :resource, inclusion: { in: RESOURCES + ['operations'] }
  validates :operation, inclusion: { in: %w[create update delete] }
  validates :state, inclusion: { in: UNRESOLVED + %w[confirmed rejected] }
  validates :origin, :target, :revision, format: { with: /\A[0-9a-f]{64}\z/ }
  validates :scope_snapshot, :plan, :actor_id, presence: true
  validate :ownership, on: :create
  validate :immutable_request, on: :update

  private

  def ownership
    errors.add(:actor_id, :invalid) unless AccountUser.exists?(account_id: account_id, user_id: actor_id)
    return if unit && unit.account_id == account_id && JrcContactCenter::ConfigurationAuditSnapshot.capture(unit)['scope'] == scope_snapshot

    errors.add(:unit, :invalid)
  end

  def immutable_request
    valid = UNRESOLVED.include?(state_in_database) && (changes.keys - %w[updated_at external_id state]).empty?
    errors.add(:base, :invalid) unless valid && (!external_id_in_database || external_id == external_id_in_database)
  end
end
