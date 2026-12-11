# Native owned receipts/storage; only the external HTTP transport is substituted.
RSpec.shared_context 'with an institutional synthesis request' do
  include_context 'with an institutional audio receipt'

  let(:parameters) { { 'text' => 'SYNTHETIC Mensagem institucional.', 'voice' => 'alloy', 'speed' => 1.0 } }
  let(:speech_endpoint) { 'https://api.openai.com/v1/audio/speech' }
  let(:provider) do
    account.jrc_ai_providers.create!(
      name: 'SYNTHETIC own institutional provider', provider_type: 'openai', default_provider: true,
      api_key: 'synthetic-institutional-speech-key', default_model: 'SYNTHETIC chat only',
      settings: { 'institutional_speech' => { 'enabled' => true, 'adapter' => 'openai_speech_v1', 'model' => 'gpt-4o-mini-tts' } }
    )
  end

  around do |example|
    with_modified_env('NICO_PROVIDER_ALLOWED_HOSTS' => 'api.openai.com') { example.run }
  end

  before do
    raise 'Committed owned synthesis receipt execution required' if ApplicationRecord.connection.transaction_open?

    travel_to(Time.zone.local(2026, 12, 11, 12))
    provider
    stub_request(:post, speech_endpoint).with(headers: { 'Authorization' => 'Bearer synthetic-institutional-speech-key' })
                                        .to_return(status: 200, body: bytes,
                                                   headers: { 'Content-Type' => 'audio/wav', 'X-Request-Id' => 'req_synthetic_institutional' })
  end
end
