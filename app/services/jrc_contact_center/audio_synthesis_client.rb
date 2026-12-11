# frozen_string_literal: true

require 'faraday'
require 'tempfile'

# Bounded provider bytes, not a published/clean asset. The native library must
# still scan, decode, authorize and commit the immutable version independently.
class JrcContactCenter::AudioSynthesisClient
  def initialize(account:)
    @account = account
  end

  def with_audio(parameters:, authorize:, expected_fingerprint: nil)
    raise ArgumentError, 'A current authority callback and an owned audio consumer are required' unless authorize.is_a?(Proc) && block_given?

    authorize!(authorize)
    configuration = JrcAi::SpeechSynthesis::Configuration.new(account: @account).call
    fingerprint = configuration.fingerprint
    if expected_fingerprint && expected_fingerprint != fingerprint
      raise JrcAi::SpeechSynthesis::Error, :speech_configuration_changed
    end
    body = JrcAi::SpeechSynthesis::Request.new(configuration: configuration).call(parameters)
    Tempfile.create(['jrc-cc-synthesis-', '.wav']) do |file|
      upload, input, response = receive!(configuration, body, file)
      reauthorize!(authorize, fingerprint)
      yield upload, provenance(configuration, body, input, response)
    end
  rescue Faraday::TimeoutError, Faraday::ConnectionFailed, Faraday::SSLError
    raise JrcAi::SpeechSynthesis::Error, :speech_outcome_unknown
  end

  private

  def authorize!(callback)
    raise Pundit::NotAuthorizedError unless callback.call
  end

  def receive!(configuration, body, file)
    file.binmode
    response = generate!(configuration, body, file)
    validate_response!(response, file)
    file.flush
    file.rewind
    upload = ActionDispatch::Http::UploadedFile.new(tempfile: file, filename: 'nico-message.wav', type: 'audio/wav')
    input = JrcContactCenter::AudioFileInput.new(file: upload)
    raise JrcAi::SpeechSynthesis::Error, :speech_response_invalid unless input.content_type == 'audio/wav'

    [upload, input, response]
  end

  def reauthorize!(authorize, fingerprint)
    authorize!(authorize)
    current = JrcAi::SpeechSynthesis::Configuration.new(account: @account).call
    raise JrcAi::SpeechSynthesis::Error, :speech_configuration_changed unless current.fingerprint == fingerprint
  end

  def generate!(configuration, body, file)
    connection(configuration).post('audio/speech') do |request|
      request.body = JSON.generate(body)
      request.options.on_data = lambda do |chunk, _received, _environment|
        maximum = JrcContactCenter::AudioFileInput.max_bytes
        raise JrcAi::SpeechSynthesis::Error, :speech_audio_too_large if file.size + chunk.bytesize > maximum

        file.write(chunk)
      end
    end
  end

  def connection(configuration)
    Faraday.new(url: "#{configuration.provider.request_base_url}/") do |http|
      http.headers['Authorization'] = "Bearer #{configuration.provider.api_key}"
      http.headers['Content-Type'] = 'application/json'
      http.headers['Accept'] = 'audio/wav'
      http.options.open_timeout = 10
      http.options.timeout = 120
      # No retry/redirect middleware: an uncertain charged generation is not repeated.
      http.adapter Faraday.default_adapter
    end
  end

  def validate_response!(response, file)
    raise JrcAi::SpeechSynthesis::Error, :speech_provider_rejected unless response.success?

    type = response.headers['content-type'].to_s.split(';', 2).first.to_s.downcase
    valid = %w[audio/wav audio/x-wav audio/vnd.wave].include?(type) && file.size.positive?
    raise JrcAi::SpeechSynthesis::Error, :speech_response_invalid unless valid
  end

  def provenance(configuration, body, input, response)
    request_id = response.headers['x-request-id'].to_s
    request_id = nil unless request_id.match?(/\A[A-Za-z0-9_-]{1,128}\z/)
    { 'source_kind' => 'nico_synthesis', 'account_id' => @account.id.to_s, 'provider_id' => configuration.provider.id.to_s,
      'adapter' => 'openai_speech_v1', 'requested_model' => configuration.model, 'provider_reported_model' => nil,
      'source_text' => body.fetch(:input), 'voice' => body.fetch(:voice), 'speed' => body.fetch(:speed),
      'instructions' => body[:instructions], 'response_format' => body.fetch(:response_format),
      'provider_request_id' => request_id, 'audio_sha256' => input.sha256, 'byte_size' => input.byte_size,
      'generated_at' => Time.current.iso8601, 'native_inspection_required' => true }.freeze
  end
end
