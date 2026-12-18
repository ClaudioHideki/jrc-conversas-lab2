require 'rails_helper'

RSpec.describe JrcAi::SpeechSynthesis::Configuration do
  let(:account) { create(:account) }
  let(:settings) { { 'institutional_speech' => { 'enabled' => true, 'adapter' => 'openai_speech_v1', 'model' => 'gpt-4o-mini-tts' } } }
  let(:provider) do
    JrcAi::Provider.create!(account: account, name: 'SYNTHETIC selected account AI', provider_type: 'openai',
                            api_key: 'synthetic-account-key', default_model: 'synthetic-chat', default_provider: true, settings: settings)
  end

  around do |example|
    with_modified_env('NICO_PROVIDER_ALLOWED_HOSTS' => 'api.openai.com,synthetic.example.test') { example.run }
  end

  before do
    travel_to(Time.zone.local(2026, 12, 10, 12))
    provider
  end

  it 'uses only the explicitly enabled speech model of the selected native Account provider' do
    result = described_class.new(account: account).call
    expect(result.provider.id).to eq(provider.id)
    expect(result.descriptor).to include(model: 'gpt-4o-mini-tts', maximum_characters: 4096, response_format: 'wav',
                                         instructions_supported: true, external_capability_homologated: false)
    expect(result.descriptor.to_json).not_to include('synthetic-account-key', 'synthetic-chat')
  end

  [nil, false, {}, { 'enabled' => false }].each_with_index do |value, index|
    it "requires explicit per-Account opt-in for absent or disabled setting #{index}" do
      provider.update!(settings: { 'institutional_speech' => value })
      expect { described_class.new(account: account).call }
        .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_not_enabled) }
    end
  end

  it 'does not switch to a different provider when the selected compatible chat provider lacks the speech adapter' do
    provider.update!(provider_type: 'custom', base_url: 'https://api.openai.com')
    JrcAi::Provider.create!(account: account, name: 'SYNTHETIC alternate', provider_type: 'openai',
                            api_key: 'synthetic-alternate-key', default_model: 'synthetic-chat', settings: settings)
    expect { described_class.new(account: account).call }
      .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_adapter_unavailable) }
  end

  it 'does not infer the Speech API contract for an arbitrary allowed chat-compatible host' do
    provider.update!(base_url: 'https://synthetic.example.test')
    expect { described_class.new(account: account).call }
      .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_adapter_unavailable) }
  end

  it 'refuses a foreign Account provider even if a resolver returns it' do
    foreign = provider.dup
    foreign.account = create(:account)
    allow(JrcAi::AccountProvider).to receive(:resolve).with(account).and_return(foreign)
    expect { described_class.new(account: account).call }
      .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_scope_unverified) }
  end

  ['synthetic-chat', 'gpt-realtime-2.1-mini', 'unknown-speech', nil].each_with_index do |model, index|
    it "refuses unsupported or wrong-endpoint model #{index} without guessing a replacement" do
      provider.update!(settings: { 'institutional_speech' => settings.fetch('institutional_speech').merge('model' => model) })
      expect { described_class.new(account: account).call }
        .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_configuration_invalid) }
    end
  end

  it 'fails closed on the documented legacy adapter retirement date' do
    travel_to(Time.zone.local(2027, 1, 6, 12)) do
      expect { described_class.new(account: account).call }
        .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_adapter_retired) }
    end
  end

  it 'binds the configuration to the current credential without exposing it' do
    previous = described_class.new(account: account).call.fingerprint
    provider.update!(api_key: 'synthetic-changed-key')
    expect(described_class.new(account: account).call.fingerprint).not_to eq(previous)
  end

  it 'refuses an inactive Account without borrowing an otherwise configured provider' do
    account.update!(status: :suspended)
    expect { described_class.new(account: account).call }
      .to raise_error(JrcAi::SpeechSynthesis::Error) { |error| expect(error.code).to eq(:speech_account_inactive) }
  end
end
