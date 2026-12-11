# frozen_string_literal: true

require 'digest'

# A draft locator is never a grant; current authority is checked before and after storage I/O.
class JrcContactCenter::AudioSynthesisBytes
  def initialize(access:)
    @access = access
  end

  def call(unit_id:, key:)
    record = @access.transaction { readable!(unit_id, key) }
    bytes = read_verified(record)
    confirm_read!(record)
    bytes
  rescue ActiveStorage::IntegrityError
    raise JrcContactCenter::OperationError, 'institutional_audio_integrity_failed'
  rescue ActiveStorage::FileNotFoundError, IOError, SystemCallError
    raise JrcContactCenter::OperationError.new('institutional_audio_bytes_unavailable', status: :service_unavailable)
  end

  private

  def read_verified(record)
    record.blob.open do |file|
      limit = JrcContactCenter::AudioFileInput.max_bytes
      valid = record.byte_size.positive? && record.byte_size <= limit && file.size == record.byte_size
      raise ActiveStorage::IntegrityError unless valid

      content = file.read(record.byte_size + 1)
      valid = content.bytesize == record.byte_size && Digest::SHA256.hexdigest(content) == record.output_sha256
      raise ActiveStorage::IntegrityError unless valid

      content
    end
  end

  def confirm_read!(record)
    @access.transaction do
      current = readable!(record.unit_id, record.idempotency_key)
      valid = current.blob_id == record.blob_id && current.output_sha256 == record.output_sha256
      raise ActiveStorage::IntegrityError unless valid

      snapshot = JrcContactCenter::ConfigurationAuditSnapshot.capture(current)
      JrcContactCenter::ConfigurationAudit.write!(current, action: 'read', before: snapshot, after: snapshot)
    end
  end

  def readable!(unit_id, key)
    record = @access.find!(unit_id: unit_id, key: key)
    raise JrcContactCenter::OperationError.new('speech_preview_not_ready', status: :conflict) unless record.state == 'ready' && record.blob

    record
  end
end
