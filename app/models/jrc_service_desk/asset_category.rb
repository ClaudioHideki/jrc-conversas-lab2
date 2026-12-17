# frozen_string_literal: true

class JrcServiceDesk::AssetCategory < JrcServiceDesk::UnitRecord
  ICONS = %w[box smartphone laptop server monitor tablet headphones keyboard mouse webcam plug printer router camera].freeze
  COLORS = %w[blue green amber violet slate].freeze
  TRACKING = %w[individual quantity both].freeze

  belongs_to :parent, class_name: 'JrcServiceDesk::AssetCategory', optional: true
  has_many :operational_resources, dependent: :restrict_with_error

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { scope: %i[account_id unit_id] }
  validates :description, length: { maximum: 2000 }, allow_nil: true
  validates :icon, inclusion: { in: ICONS }
  validates :color, inclusion: { in: COLORS }
  validates :tracking, inclusion: { in: TRACKING }
  validates :position, numericality: { only_integer: true, in: 0..10_000 }
  validate :validate_parent
  validate :validate_fields
  validate :validate_status_transitions

  private

  def validate_status_transitions
    statuses = JrcServiceDesk::OperationalResource::ASSET_STATUSES
    return if status_transitions.is_a?(Hash) && status_transitions.all? do |from, targets|
      statuses.include?(from) && targets.is_a?(Array) && (targets - statuses).empty? && targets.uniq == targets
    end

    errors.add(:status_transitions, 'invalid operational status transitions')
  end

  def validate_parent
    validate_unit_reference(:parent)
    ancestor = parent
    visited = [id].compact
    while ancestor
      if visited.include?(ancestor.id)
        errors.add(:parent, 'must not contain a cycle')
        break
      end
      visited << ancestor.id
      ancestor = ancestor.parent
    end
  end

  def validate_fields
    definitions = JrcServiceDesk::AssetFields.new(field_definitions)
    definitions.validate!
    return unless persisted?

    previous = field_definitions_in_database.index_by { |field| field.fetch('key') }
    current = field_definitions.index_by { |field| field.fetch('key') }
    if previous.any? { |key, field| !current.key?(key) || current[key]['type'] != field['type'] }
      errors.add(:field_definitions, 'existing field keys and types are immutable; disable old fields')
    end
  rescue ArgumentError
    errors.add(:field_definitions, 'invalid definitions')
  end
end
