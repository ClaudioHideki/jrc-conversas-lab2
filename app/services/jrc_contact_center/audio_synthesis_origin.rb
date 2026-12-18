# frozen_string_literal: true

require 'tempfile'

# Uses the existing AudioUploads origin protocol, without accepting a browser-supplied blob.
class JrcContactCenter::AudioSynthesisOrigin
  Metadata = Struct.new(:filename, :content_type, :byte_size, :sha256, keyword_init: true)
  attr_reader :unit_id, :source_kind, :released_blob

  def initialize(access:, record:)
    @access = access
    @record = record
    @unit_id = record.unit_id.to_s
    @source_kind = 'nico_synthesis'
  end

  def digest_binding
    { 'operation' => 'institutional_audio_synthesis_v1', 'request_id' => @record.id.to_s,
      'account_id' => @record.account_id.to_s, 'unit_id' => unit_id,
      'provider_id' => @record.provider_id.to_s, 'output_sha256' => @record.output_sha256 }
  end

  def metadata
    Metadata.new(filename: 'nico-message.wav', content_type: 'audio/wav', byte_size: @record.byte_size, sha256: @record.output_sha256)
  end

  def authorize!(unit)
    @record = @access.find!(unit_id: unit.id, key: @record.idempotency_key)
    valid = unit.id.to_s == unit_id && %w[ready saved].include?(@record.state)
    raise JrcContactCenter::OperationError.new('speech_preview_not_ready', status: :conflict) unless valid
  end

  def check_revision!
    raise JrcContactCenter::OperationError.new('speech_already_saved', status: :conflict) unless @record.state == 'ready'
  end

  def with_upload
    bytes = JrcContactCenter::AudioSynthesisBytes.new(access: @access).call(unit_id: unit_id, key: @record.idempotency_key)
    Tempfile.create(['jrc-cc-synthesis-save-', '.wav']) do |file|
      file.binmode
      file.write(bytes)
      file.flush
      file.rewind
      yield ActionDispatch::Http::UploadedFile.new(tempfile: file, filename: 'nico-message.wav', type: 'audio/wav')
    end
  end

  def record_copy!(version)
    current = @access.find!(unit_id: unit_id, key: @record.idempotency_key).lock!
    check_revision!
    @released_blob = current.blob
    JrcContactCenter::AudioSynthesisVersion.create!(
      account: @access.library.account, unit_id: unit_id, audio_synthesis_request: current, audio_version: version
    )
    current.update!(state: 'saved', saved_version: version, blob: nil)
    @record = current
  end
end
