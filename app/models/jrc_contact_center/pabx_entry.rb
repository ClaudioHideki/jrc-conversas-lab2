# frozen_string_literal: true

# Imported configuration is never a credential, active route, or trusted media.
class JrcContactCenter::PabxEntry < JrcContactCenter::ApplicationRecord
  include JrcContactCenter::AdministrativeAuditable

  RESOURCES = %w[extensions numbers ivr audio hours].freeze

  belongs_to :unit, class_name: 'JrcContactCenter::Unit'
  encrypts :content
  self.filter_attributes += [:content]
  validates :resource, inclusion: { in: RESOURCES }
  validates :external_id, format: { with: /\A[1-9][0-9]{0,14}\z/ }
  validates :origin, format: { with: /\A[0-9a-f]{64}\z/ }
  validates :content, :scope_snapshot, presence: true
  validate :consistent_unit
  validate :immutable_reference, on: :update

  private

  def consistent_unit
    return if unit && unit.account_id == account_id && scope_snapshot == JrcContactCenter::ConfigurationAuditSnapshot.capture(unit).fetch('scope')

    errors.add(:unit, :invalid)
  end

  def immutable_reference
    errors.add(:base, :invalid) if (changes.keys & %w[account_id unit_id origin resource external_id scope_snapshot]).any?
  end
end
