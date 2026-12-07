# frozen_string_literal: true

# Technical memory/request bounds, not a provider capacity or retention policy.
class JrcContactCenter::RecordingArchiveInput
  MAX_ENTRIES = 20
  MAX_BYTES = 40.megabytes
  KEYS = %w[call_session_id recording_id].freeze

  def self.limits
    { max_entries: MAX_ENTRIES, max_bytes: MAX_BYTES }
  end

  def self.call(items)
    invalid! unless items.is_a?(Array) && items.length.between?(1, MAX_ENTRIES)

    rows = items.map { |item| normalize(item) }
    invalid! unless rows.pluck('recording_id').uniq.length == rows.length
    rows.freeze
  end

  def self.normalize(item)
    row = item.respond_to?(:to_unsafe_h) ? item.to_unsafe_h : item
    invalid! unless row.is_a?(Hash)

    row = row.stringify_keys
    invalid! unless row.keys.sort == KEYS && row.values.all? { |value| identifier?(value) }

    row.sort.to_h.transform_values { |value| value.dup.freeze }.freeze
  end
  private_class_method :normalize

  def self.identifier?(value)
    value.is_a?(String) && value.match?(/\A[1-9][0-9]{0,18}\z/) && value.to_i <= 9_223_372_036_854_775_807
  end
  private_class_method :identifier?

  def self.invalid!
    raise JrcContactCenter::OperationError, 'invalid_recording_archive'
  end
  private_class_method :invalid!
end
