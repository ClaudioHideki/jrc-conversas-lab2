# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::AudioSynthesisGeneration do
  self.use_transactional_tests = false
  include_context 'with an institutional synthesis request'

  it 'commits the pinned request before HTTP without holding an application transaction or inventing a version' do
    observed = nil
    stub_request(:post, speech_endpoint).to_return do
      receipt = JrcContactCenter::AudioSynthesisRequest.where(account: account).sole
      observed = [receipt.state, receipt.provider_id, receipt.input_parameters,
                  ApplicationRecord.connection.open_transactions, JrcContactCenter::AudioVersion.where(account: account).count]
      { status: 200, body: bytes, headers: { 'Content-Type' => 'audio/wav' } }
    end
    result = described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    expect(observed).to eq(['processing', provider.id, parameters, 0, 0])
    expect(result.state).to eq('ready')
    expect(result.blob.download).to eq(bytes)
    expect(result.provenance).to include('source_kind' => 'nico_synthesis', 'provider_id' => provider.id.to_s, 'source_text' => parameters['text'])
    expect(result.observation).to include('state' => 'clean', 'probe_state' => 'valid', 'observed_sha256' => Digest::SHA256.hexdigest(bytes))
    expect(result.saved_version_id).to be_nil
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'replays an accepted receipt without another provider request or another private blob' do
    service = described_class.new(context: context)
    first = service.call(unit_id: unit.id, key: key, parameters: parameters)
    count = ActiveStorage::Blob.count
    second = service.call(unit_id: unit.id, key: key, parameters: parameters.deep_dup)
    expect(second.id).to eq(first.id)
    expect(second.blob_id).to eq(first.blob_id)
    expect(ActiveStorage::Blob.count).to eq(count)
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account).count).to eq(1)
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'preserves a received provider/model identity after the account default changes' do
    service = described_class.new(context: context)
    first = service.call(unit_id: unit.id, key: key, parameters: parameters)
    provider.update!(default_provider: false, active: false)
    account.jrc_ai_providers.create!(name: 'SYNTHETIC new chat default', provider_type: 'anthropic', default_provider: true)
    second = service.call(unit_id: unit.id, key: key, parameters: parameters)
    expect(second.id).to eq(first.id)
    expect(second.provider_id).to eq(provider.id)
    expect(second.configuration.fetch('model')).to eq('gpt-4o-mini-tts')
    expect(second.blob.download).to eq(bytes)
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'refuses changed text under a previously used key rather than charging another generation' do
    service = described_class.new(context: context)
    first = service.call(unit_id: unit.id, key: key, parameters: parameters)
    expect do
      service.call(unit_id: unit.id, key: key, parameters: parameters.merge('text' => 'SYNTHETIC changed input'))
    end.to raise_error(JrcContactCenter::OperationError, 'speech_request_key_conflict')
    expect(first.reload.input_parameters).to eq(parameters)
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'preserves an uncertain timeout durably and never resubmits the same key' do
    stub_request(:post, speech_endpoint).to_timeout
    service = described_class.new(context: context)
    expect { service.call(unit_id: unit.id, key: key, parameters: parameters) }.to raise_error(JrcAi::SpeechSynthesis::Error)
    record = JrcContactCenter::AudioSynthesisRequest.where(account: account).sole
    expect(record.state).to eq('uncertain')
    expect(record.result_code).to eq('speech_outcome_unknown')
    expect(record.input_parameters).to eq(parameters)
    expect(service.call(unit_id: unit.id, key: key, parameters: parameters).id).to eq(record.id)
    expect(record.blob_id).to be_nil
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'retains a rejected generation without exposing its provider error body' do
    stub_request(:post, speech_endpoint).to_return(status: 429, body: 'SYNTHETIC_PRIVATE_PROVIDER_BODY')
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_provider_rejected')
    record = JrcContactCenter::AudioSynthesisRequest.where(account: account).sole
    expect(record.state).to eq('failed')
    expect(record.result_code).to eq('speech_provider_rejected')
    expect(JrcContactCenter::AudioSynthesisPresenter.call(record).to_json).not_to include('SYNTHETIC_PRIVATE_PROVIDER_BODY')
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'refuses missing TTS capability before creating a receipt or calling a provider' do
    provider.update!(settings: {})
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_not_enabled')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'does not fall back to another account provider with an unsupported preferred capability' do
    provider.update!(provider_type: 'custom', base_url: 'https://api.openai.com')
    account.jrc_ai_providers.create!(name: 'SYNTHETIC alternate speech', provider_type: 'openai',
                                     api_key: 'synthetic-alternate-key', default_model: 'SYNTHETIC alternate', settings: provider.settings)
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_adapter_unavailable')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'refuses an inaccessible unit before any provider operation' do
    expect do
      described_class.new(context: context).call(unit_id: units.last.id, key: key, parameters: parameters)
    end.to raise_error(ActiveRecord::RecordNotFound)
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'refuses a disabled unit without creating a charged request' do
    unit.update!(status: 'inactive')
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(ActiveRecord::RecordNotFound)
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'revalidates current configuration permission before releasing received output' do
    stub_request(:post, speech_endpoint).to_return do
      member.custom_role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_audit])
      { status: 200, body: bytes, headers: { 'Content-Type' => 'audio/wav' } }
    end
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(Pundit::NotAuthorizedError)
    record = JrcContactCenter::AudioSynthesisRequest.where(account: account).sole
    expect(record.state).to eq('uncertain')
    expect(record.blob_id).to be_nil
    expect(JrcContactCenter::AudioVersion.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'revalidates current corporate coverage after receiving the provider response' do
    stub_request(:post, speech_endpoint).to_return do
      account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
      { status: 200, body: bytes, headers: { 'Content-Type' => 'audio/wav' } }
    end
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(ActiveRecord::RecordNotFound)
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account).sole.blob_id).to be_nil
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'does not accept output if the provider connection changes during generation' do
    stub_request(:post, speech_endpoint).to_return do
      provider.update!(api_key: 'synthetic-replacement-connection')
      { status: 200, body: bytes, headers: { 'Content-Type' => 'audio/wav' } }
    end
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_configuration_changed')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account).sole.state).to eq('uncertain')
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'does not label a successful JSON body as generated audio' do
    stub_request(:post, speech_endpoint).to_return(status: 200, body: '{"success":true}', headers: { 'Content-Type' => 'application/json' })
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_response_invalid')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account).sole.blob_id).to be_nil
    expect(JrcContactCenter::AudioVersion.where(account: account)).to be_empty
  end

  it 'refuses oversized output at the existing upload bound without a second request' do
    allow(JrcContactCenter::AudioFileInput).to receive(:max_bytes).and_return(16)
    expect do
      described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_audio_too_large')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account).sole.blob_id).to be_nil
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'refuses a surrounding application transaction before creating a charged request' do
    ApplicationRecord.transaction do
      expect do
        described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
      end.to raise_error(JrcAi::SpeechSynthesis::Error, 'speech_requires_independent_execution')
    end
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'keeps the input and internal connection fingerprint out of record inspection and request-log filtering' do
    record = described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    expect(record.inspect).not_to include(parameters['text'], record.configuration_fingerprint, key)
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    expect(filter.filter('institutional_speech_parameters' => parameters)).to eq('institutional_speech_parameters' => '[FILTERED]')
    payload = JrcContactCenter::AudioSynthesisPresenter.call(record).to_json
    expect(payload).not_to include(provider.api_key, record.configuration_fingerprint, 'blob_id')
    changes = Audited.audit_class.where(auditable: record).pluck(:audited_changes).to_json
    expect(changes).not_to include(parameters['text'], provider.api_key, record.configuration_fingerprint)
  end

  it 'replays a processing receipt without guessing completion or issuing another request' do
    access = JrcContactCenter::AudioSynthesisAccess.new(context: context)
    record, claimed = JrcContactCenter::AudioSynthesisReceipts.new(access: access).claim!(unit_id: unit.id, key: key, parameters: parameters)
    replay = described_class.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    expect(claimed).to be(true)
    expect(replay.id).to eq(record.id)
    expect(replay.state).to eq('processing')
    expect(replay.blob_id).to be_nil
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end
end
