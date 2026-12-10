# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Native institutional speech capabilities use current audio-library authority', type: :request do
  include_context 'with an institutional audio receipt'

  let(:headers) { actor.create_new_auth_token }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/configuration" }
  let(:provider) do
    account.jrc_ai_providers.create!(
      name: 'SYNTHETIC configured voice provider', provider_type: 'openai', default_model: 'SYNTHETIC chat only',
      api_key: 'synthetic-not-an-external-key', default_provider: true,
      settings: { 'institutional_speech' => { 'enabled' => true, 'adapter' => 'openai_speech_v1', 'model' => 'gpt-4o-mini-tts' } }
    )
  end

  before do
    travel_to(Time.zone.local(2026, 12, 10, 12))
    provider
  end

  it 'returns the exact implemented descriptor for the authorized unit without credentials or generation' do
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to eq('no-store')
    expected = {
      'provider_id' => provider.id.to_s, 'unit_id' => unit.id.to_s, 'model' => 'gpt-4o-mini-tts', 'adapter' => 'openai_speech_v1',
      'voices' => %w[alloy ash coral echo fable onyx nova sage shimmer ballad verse marin cedar],
      'maximum_characters' => 4096, 'speed_minimum' => 0.25, 'speed_maximum' => 4.0, 'instructions_supported' => true,
      'response_format' => 'wav', 'supported_until' => '2027-01-05', 'external_capability_homologated' => false
    }
    expect(response.parsed_body).to eq(
      'contract_version' => 1, 'account_id' => account.id.to_s, 'item' => expected, 'provider_call_performed' => false
    )
    expect(response.body).not_to include(provider.api_key, provider.default_model, 'fingerprint', 'base_url', 'signed_id')
    expect(response.parsed_body.fetch('item').fetch('external_capability_homologated')).to be(false)
    expect(a_request(:post, %r{https://api\.openai\.com/})).not_to have_been_made
  end

  it 'does not grant AI administration to an authorized native audio configurator' do
    get '/api/v1/profile', headers: headers
    own = response.parsed_body.fetch('accounts').find { |row| row.fetch('id') == account.id }
    expect(own.fetch('permissions')).not_to include('administrator')
    expect(own.fetch('permissions')).to include('jrc_contact_center_configure')
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    get "/api/v1/accounts/#{account.id}/jrc_ai/providers", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'refuses another current unit without exposing account voice capabilities' do
    get endpoint, headers: headers, params: { unit_id: units.last.id }
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).not_to have_key('item')
    expect(response.body).not_to include(provider.api_key)
  end

  it 'refuses a foreign unit even when its identifier is known' do
    other = create(:account)
    foreign = JrcContactCenter::Unit.create!(account: other, code: 'FOREIGN', name: 'SYNTHETIC foreign unit', kind: 'sac')
    get endpoint, headers: headers, params: { unit_id: foreign.id }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(foreign.name, provider.api_key)
  end

  it 'ignores caller-selected provider, model, actor and account claims instead of using them as authority' do
    foreign = create(:account).jrc_ai_providers.create!(
      name: 'SYNTHETIC foreign provider', provider_type: 'openai', default_model: 'SYNTHETIC foreign model'
    )
    get endpoint, headers: headers, params: { unit_id: unit.id, provider_id: foreign.id, model: foreign.default_model,
                                              user_id: create(:user).id, account_id: foreign.account_id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('account_id')).to eq(account.id.to_s)
    expect(response.parsed_body.fetch('item')).to include('provider_id' => provider.id.to_s, 'model' => 'gpt-4o-mini-tts')
    expect(response.body).not_to include(foreign.default_model, foreign.name)
  end

  it 'withdraws the descriptor after configuration permission is revoked' do
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    member.custom_role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_listen])
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('item')
  end

  it 'withdraws the descriptor after the native business-unit coverage is revoked' do
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    account.jrc_crm_user_business_units.where(user: actor).each { |coverage| coverage.update!(active: false) }
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).not_to have_key('item')
  end

  it 'does not bypass the account feature gate' do
    account.disable_features!('jrc_contact_center')
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('item')
  end

  it 'does not infer synthesis from an ordinary chat configuration or activate the provider' do
    provider.update!(settings: {})
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('speech_not_enabled')
    expect(provider.reload.settings).to eq({})
    expect(a_request(:post, %r{https://api\.openai\.com/})).not_to have_been_made
  end

  it 'does not fall back to an inactive account provider or claim external availability' do
    provider.update!(active: false)
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('speech_provider_unavailable')
    expect(response.parsed_body).not_to have_key('item')
    expect(provider.reload.active).to be(false)
  end

  it 'requires an explicit valid unit and rejects malformed selectors before returning capabilities' do
    get endpoint, headers: headers
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body).to eq('error' => a_string_starting_with('param is missing or the value is empty: unit_id'))
    get endpoint, headers: headers, params: { unit_id: 'not-an-identifier' }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body).to eq('contract_version' => 1, 'account_id' => account.id.to_s, 'error' => 'invalid_institutional_audio')
    expect(a_request(:post, %r{https://api\.openai\.com/})).not_to have_been_made
  end

  it 'reads the current reviewed model without creating audio, usage, audit or publication records' do
    counts = [JrcContactCenter::AudioAsset, JrcContactCenter::AudioVersion, JrcAi::UsageEvent, Audited.audit_class]
    original = counts.map(&:count)
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    expect(counts.map(&:count)).to eq(original)
    settings = provider.settings.deep_dup
    settings.fetch('institutional_speech')['model'] = 'tts-1'
    provider.update!(settings: settings)
    current = counts.map(&:count)
    get endpoint, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('model' => 'tts-1', 'instructions_supported' => false)
    expect(counts.map(&:count)).to eq(current)
    expect(a_request(:post, %r{https://api\.openai\.com/})).not_to have_been_made
  end
end
