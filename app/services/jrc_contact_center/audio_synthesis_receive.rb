# frozen_string_literal: true

# Own staging, actual native scan/decode, final authority and one received outcome.
class JrcContactCenter::AudioSynthesisReceive
  def initialize(access:)
    @access = access
    @library = access.library
  end

  def call(record:, upload:, provenance:)
    input = JrcContactCenter::AudioFileInput.new(file: upload)
    blob = JrcContactCenter::PrivateAudioBlob.upload(file: upload, filename: input.filename, content_type: input.content_type)
    input.verify_stored!(blob)
    observation = JrcContactCenter::AudioSafetyObservation.new(access: @library).receive!(unit_id: record.unit_id, blob: blob, input: input)
    @access.transaction do
      current = @access.find!(unit_id: record.unit_id, key: record.idempotency_key).lock!
      raise JrcContactCenter::OperationError.new('speech_request_no_longer_processing', status: :conflict) unless current.state == 'processing'

      current.update!(state: 'ready', blob: blob, byte_size: input.byte_size, output_sha256: input.sha256,
                      provenance: provenance.merge('unit_id' => current.unit_id.to_s),
                      observation: observation.as_json)
      current
    end
  ensure
    # A committed receipt protects its own bytes just like the final native version.
    JrcContactCenter::PrivateAudioBlob.clean_uncommitted(blob)
  end
end
