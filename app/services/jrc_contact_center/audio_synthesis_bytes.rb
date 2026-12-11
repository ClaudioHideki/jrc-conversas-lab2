require 'digest'

# frozen_string_literal: true

# A draft byte locator is never a grant; check current authority before and after storage I/O.
class JrcContactCenter::AudioSynthesisBytes
  def initialize(access:)
    @access = access
  end

  def call(unit_id:, key:)
    record = @access.transaction { readable!(unit_id, key) }
    bytes = record.blob.open do |file|
      limit = JrcContactCenter::AudioFileInput.max_bytes
      raise ActiveStorage::IntegrityError unless record.byte_size.positive? && record.byte_size <= limit && file.size == record.byte_size

      content = file.read(record.byte_size + 1)
      raise ActiveStorage::IntegrityError unless content.bytesize == record.byte_size && Digest::SHA256.hexdigest(content) == record.output_sha256

      content
    end
    @access.transaction do
      current = readable!(unit_id, key)
      raise ActiveStorage::IntegrityError unless current.blob_id == record.blob_id && current.output_sha256 == record.output_sha256

      snapshot = JrcContactCenter::ConfigurationAuditSnapshot.capture(current)
      JrcContactCenter::ConfigurationAudit.write!(current, action: 'read', before: snapshot, after: snapshot)
    end
    bytes
  rescue ActiveStorage::IntegrityError
    raise JrcContactCenter::OperationError, 'institutional_audio_integrity_failed'
  rescue ActiveStorage::FileNotFoundError, IOError, SystemCallError
    raise JrcContactCenter::OperationError.new('institutional_audio_bytes_unavailable', status: :service_unavailable)
  end

  private

  def readable!(unit_id, key)
    record = @access.find!(unit_id: unit_id, key: key)
    raise JrcContactCenter::OperationError.new('speech_preview_not_ready', status: :conflict) unless record.state == 'ready' && record.blob

    record
  end
end
