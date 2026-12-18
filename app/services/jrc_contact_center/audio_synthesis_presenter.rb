# frozen_string_literal: true

# Called only after current actor/unit authorization. No credential or internal fingerprint.
class JrcContactCenter::AudioSynthesisPresenter
  def self.call(record)
    { id: record.id.to_s, unit_id: record.unit_id.to_s, request_key: record.idempotency_key, state: record.state,
      input_parameters: record.input_parameters, provider_id: record.provider_id.to_s,
      model: record.configuration.fetch('model'), result_code: record.result_code,
      saved_version_id: record.saved_version_id&.to_s,
      output_sha256: record.output_sha256, byte_size: record.byte_size, content_type: record.output_sha256 ? 'audio/wav' : nil,
      media: record.observation.fetch('metadata', {}).slice(*JrcContactCenter::AudioMediaMetadata::FIELDS),
      generated_at: record.provenance['generated_at'], created_at: record.created_at,
      automatic_retry_allowed: false }
  end
end
