# frozen_string_literal: true

class JrcContactCenter::RecordingPolicyCriteria
  CATEGORIES = %w[queue_ids team_ids ivr_ids extension_ids call_types].freeze
  COMPANY_CATEGORIES = (CATEGORIES + %w[company_ids]).freeze
  PROVIDER_CATEGORIES = %w[ivr_ids extension_ids call_types].freeze

  def self.categories(schema_version)
    return CATEGORIES if schema_version == 3
    return COMPANY_CATEGORIES if schema_version == 4

    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria'
  end

  def self.parse(values, schema_version: 3)
    valid = values.is_a?(Hash) && values.keys.sort == categories(schema_version).sort
    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria' unless valid

    values.to_h do |category, items|
      [category, normalize(items, native: %w[queue_ids team_ids company_ids].include?(category))]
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
    matching_categories(criteria).all? { |key| criteria.fetch(key).empty? || criteria.fetch(key).intersect?(context.fetch(key)) }
  end

  def self.whole_unit?(criteria)
    matching_categories(criteria).all? { |key| criteria.fetch(key).empty? }
  end

  def self.provider_criteria?(criteria)
    PROVIDER_CATEGORIES.any? { |key| criteria.fetch(key).any? }
  end

  def self.matching_categories(criteria)
    return CATEGORIES if criteria.keys.sort == CATEGORIES.sort
    return COMPANY_CATEGORIES if criteria.keys.sort == COMPANY_CATEGORIES.sort

    raise JrcContactCenter::OperationError, 'invalid_recording_policy_criteria'
  end

  private_class_method :normalize, :opaque_reference, :matching_categories
end
