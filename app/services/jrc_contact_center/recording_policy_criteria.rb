# frozen_string_literal: true

class JrcContactCenter::RecordingPolicyCriteria
  CATEGORIES = %w[queue_ids team_ids ivr_ids extension_ids call_types].freeze
  PROVIDER_CATEGORIES = %w[ivr_ids extension_ids call_types].freeze

  def self.parse(values)
    valid = values.is_a?(Hash) && values.keys.sort == CATEGORIES.sort
    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria' unless valid

    values.to_h do |category, items|
      [category, normalize(items, native: %w[queue_ids team_ids].include?(category))]
    end
  end

  def self.normalize(values, native:)
    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria' unless values.is_a?(Array)

    normalized = values.map { |value| native ? JrcServiceDesk::Input.id(value).to_s : opaque_reference(value) }
    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria' unless normalized.uniq.length == normalized.length

    normalized.sort
  end

  def self.opaque_reference(value)
    valid = value.is_a?(String) && value.valid_encoding? && value.present? && value.bytesize <= 200 && value.exclude?("\0")
    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria' unless valid

    value
  end

  def self.matches?(criteria, context)
    CATEGORIES.all? { |key| criteria.fetch(key).empty? || criteria.fetch(key).intersect?(context.fetch(key)) }
  end

  def self.whole_unit?(criteria)
    CATEGORIES.all? { |key| criteria.fetch(key).empty? }
  end

  def self.provider_criteria?(criteria)
    PROVIDER_CATEGORIES.any? { |key| criteria.fetch(key).any? }
  end

  private_class_method :normalize, :opaque_reference
end
