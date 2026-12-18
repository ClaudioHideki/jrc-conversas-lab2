require 'rails_helper'

RSpec.describe JrcContactCenter::AudioSynthesisClient do
  let(:account) { create(:account) }
  let(:client) { described_class.new(account: account) }
  let(:parameters) { { 'text' => 'SYNTHETIC Mensagem institucional.', 'voice' => 'alloy', 'speed' => 1.0 } }
  let(:settings) { { 'institutional_speech' => { 'enabled' => true, 'adapter' => 'openai_speech_v1', 'model' => 'gpt-4o-mini-tts' } } }
  let(:provider) do
    JrcAi::Provider.create!(account: account, name: 'SYNTHETIC own provider', provider_type: 'openai', default_provider: true,
                            api_key: 'synthetic-own-account-key', default_model: 'synthetic-chat', settings: settings)
  end
  let(:endpoint) { 'https://api.openai.com/v1/audio/speech' }
  let(:audio) do
    pcm = "\0".b * 1_600
    'RIFF'.b + [36 + pcm.bytesize].pack('V') + 'WAVEfmt '.b +
      [16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv') + 'data'.b + [pcm.bytesize].pack('V') + pcm
  end
  let(:headers) { { 'Content-Type' => 'audio/wav', 'X-Request-Id' => 'req_synthetic_speech' } }
  let(:authorize) { proc { true } }

  around do |example|
    with_modified_env('NICO_PROVIDER_ALLOWED_HOSTS' => 'api.openai.com') { example.run }
  end

  before do
    travel_to(Time.zone.local(2026, 12, 10, 12))
    provider
    native_request = stub_request(:post, endpoint).with(headers: { 'Authorization' => 'Bearer synthetic-own-account-key' })
    native_request.to_return(status: 200, body: audio, headers: headers)
  end

  def consume(callback = authorize)
    client.with_audio(parameters: parameters, authorize: callback) do |upload, proof|
      { content: upload.tempfile.read, proof: proof, file: upload.tempfile }
    end
  end

  it 'uses native Account credentials and yields exact unverified bytes with truthful synthesis provenance' do
    result = consume
    expect(result[:content]).to eq(audio)
    expect(result[:proof]).to include('account_id' => account.id.to_s, 'provider_id' => provider.id.to_s,
                                      'audio_sha256' => Digest::SHA256.hexdigest(audio), 'requested_model' => 'gpt-4o-mini-tts',
                                      'provider_reported_model' => nil, 'native_inspection_required' => true)
    expect(result[:proof].to_json).not_to include('synthetic-own-account-key', 'synthetic-chat')
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'closes only its owned temporary file after the consumer finishes' do
    expect(consume.fetch(:file)).to be_closed
  end

  it 'authorizes before any provider request and preserves the original refusal' do
    denied = proc { raise Pundit::NotAuthorizedError }
    expect { consume(denied) }.to raise_error(Pundit::NotAuthorizedError)
    expect(a_request(:post, endpoint)).not_to have_been_made
  end

  it 'refuses an explicit negative authority result before any provider request' do
    expect { consume(proc { false }) }.to raise_error(Pundit::NotAuthorizedError)
    expect(a_request(:post, endpoint)).not_to have_been_made
  end

  it 'revalidates current authority after generation before exposing any bytes' do
    calls = 0
    current = proc do
      calls += 1
      raise Pundit::NotAuthorizedError if calls == 2

      true
    end
    expect { consume(current) }.to raise_error(Pundit::NotAuthorizedError)
    expect(calls).to eq(2)
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'refuses output after the selected Account capability is disabled during the request' do
    stub_request(:post, endpoint).to_return do
      provider.update!(settings: { 'institutional_speech' => { 'enabled' => false } })
      { status: 200, body: audio, headers: headers }
    end
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_not_enabled) }
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'refuses output after the selected credential changes without trying another provider' do
    stub_request(:post, endpoint).to_return do
      provider.update!(api_key: 'synthetic-replaced-key')
      { status: 200, body: audio, headers: headers }
    end
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_configuration_changed) }
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'does not retry a rejected provider request or expose a private error body' do
    stub_request(:post, endpoint).to_return(status: 429, body: 'SYNTHETIC_PRIVATE_PROVIDER_DETAIL')
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) do |error|
      expect(error.code).to eq(:speech_provider_rejected)
      expect(error.message).not_to include('SYNTHETIC_PRIVATE_PROVIDER_DETAIL')
    end
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'does not follow a redirect or send credentials to another host' do
    stub_request(:post, endpoint).to_return(status: 307, headers: { 'Location' => 'https://foreign.example.test/audio' })
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_provider_rejected) }
    expect(a_request(:get, 'https://foreign.example.test/audio')).not_to have_been_made
    expect(a_request(:post, 'https://foreign.example.test/audio')).not_to have_been_made
  end

  it 'rejects a successful JSON response instead of labelling it generated audio' do
    stub_request(:post, endpoint).to_return(status: 200, body: '{"status":"success"}', headers: { 'Content-Type' => 'application/json' })
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_response_invalid) }
  end

  it 'uses native byte sniffing instead of trusting an audio MIME claim' do
    stub_request(:post, endpoint).to_return(status: 200, body: 'SYNTHETIC plain text', headers: headers)
    expect { consume }.to raise_error(JrcContactCenter::OperationError, 'unsupported_institutional_audio_file')
  end

  it 'aborts oversized streamed output at the native upload bound without another attempt' do
    allow(JrcContactCenter::AudioFileInput).to receive(:max_bytes).and_return(64)
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_audio_too_large) }
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'preserves an uncertain timeout without automatically requesting another charged generation' do
    stub_request(:post, endpoint).to_timeout
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_outcome_unknown) }
    expect(a_request(:post, endpoint)).to have_been_made.once
  end

  it 'requires an explicit authority callback and an owned consumer' do
    expect { client.with_audio(parameters: parameters, authorize: nil) { raise 'Unauthorized consumer executed' } }.to raise_error(ArgumentError)
    expect { client.with_audio(parameters: parameters, authorize: authorize) }.to raise_error(ArgumentError)
    expect(a_request(:post, endpoint)).not_to have_been_made
  end

  it 'does not send a request when speech was not explicitly enabled for the selected Account' do
    provider.update!(settings: {})
    expect { consume }.to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_not_enabled) }
    expect(a_request(:post, endpoint)).not_to have_been_made
  end

  it 'refuses a durable request pinned to another configuration before any HTTP call' do
    expect do
      client.with_audio(parameters: parameters, authorize: authorize, expected_fingerprint: '0' * 64) { raise 'Consumer must not run' }
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_configuration_changed')
    expect(a_request(:post, endpoint)).not_to have_been_made
  end

  it 'accepts the exact pinned account configuration without changing the legacy consumer contract' do
    fingerprint = JrcAi::SpeechSynthesis::Configuration.new(account: account).call.fingerprint
    result = client.with_audio(parameters: parameters, authorize: authorize, expected_fingerprint: fingerprint) do |upload, proof|
      [upload.tempfile.read, proof.fetch('provider_id')]
    end
    expect(result).to eq([audio, provider.id.to_s])
    expect(a_request(:post, endpoint)).to have_been_made.once
  end
end
