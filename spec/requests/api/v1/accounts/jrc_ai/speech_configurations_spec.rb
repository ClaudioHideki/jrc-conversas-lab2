# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Account provider institutional speech configuration', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:provider) do
    account.jrc_ai_providers.create!(
      name: 'SYNTHETIC own provider', provider_type: 'openai',
      default_model: 'SYNTHETIC chat only', api_key: 'synthetic-not-an-external-key',
      settings: { 'preserved' => { 'enabled' => true } }
    )
  end
  let(:endpoint) { "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}/speech_configuration" }
  let(:revision) { JrcAi::SpeechSynthesis::ProviderSettings.revision(provider) }
  let(:payload) { { speech: { enabled: true, model: 'gpt-4o-mini-tts' }, expected_revision: revision } }

  before { travel_to(Time.zone.local(2026, 12, 10, 12)) }

  it 'provides exact implemented voice models without exposing a key or claiming an external test' do
    get "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}", headers: headers
    expect(response).to have_http_status(:ok)
    expected = %w[id provider_type name base_url default_model fast_model advanced_model monthly_token_limit
                  monthly_budget_cents active default_provider status last_validated_at last_error settings created_at updated_at
                  api_key_configured masked_api_key openai_compatible runtime_supported provider_observation speech_capabilities]
    expect(response.parsed_body.keys.sort).to eq(expected.sort)
    capabilities = response.parsed_body.fetch('speech_capabilities')
    expect(capabilities).to include('configuration_available' => true, 'external_capability_homologated' => false)
    expect(capabilities.fetch('models').pluck('id')).to eq(%w[tts-1 tts-1-hd gpt-4o-mini-tts])
    expect(response.body).not_to include(provider.api_key)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'explicitly persists only speech settings and an audit without changing chat, default or unrelated settings' do
    patch endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    expect(provider.reload.settings).to eq(
      'preserved' => { 'enabled' => true },
      'institutional_speech' => { 'enabled' => true, 'adapter' => 'openai_speech_v1', 'model' => 'gpt-4o-mini-tts' }
    )
    expect(provider.default_model).to eq('SYNTHETIC chat only')
    expect(provider.default_provider).to be(false)
    trail = Audited.audit_class.where(auditable: provider, comment: JrcAi::SpeechSynthesis::ProviderSettings::COMMENT)
    expect(trail.sole.user_id).to eq(actor.id)
    expect(trail.sole.audited_changes.to_json).not_to include(provider.api_key)
    expect(a_request(:post, %r{https://api\.openai\.com/})).not_to have_been_made
  end

  it 'uses a fresh revision after a save and preserves the first configuration on stale retry' do
    old = payload
    patch endpoint, headers: headers, params: old, as: :json
    expect(response).to have_http_status(:ok)
    first = provider.reload.settings
    patch endpoint, headers: headers, params: old.deep_merge(speech: { model: 'tts-1' }), as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body['error']).to eq('speech_configuration_changed')
    expect(provider.reload.settings).to eq(first)
  end

  it 'does not append another audit for the identical configuration at the current revision' do
    patch endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    provider.reload
    current = payload.merge(expected_revision: JrcAi::SpeechSynthesis::ProviderSettings.revision(provider))
    expect do
      patch endpoint, headers: headers, params: current, as: :json
    end.not_to(change { Audited.audit_class.where(auditable: provider).count })
    expect(response).to have_http_status(:ok)
  end

  it 'rejects a changed provider configuration instead of overwriting concurrent edits' do
    reviewed = payload
    provider.update!(fast_model: 'SYNTHETIC concurrent change')
    patch endpoint, headers: headers, params: reviewed, as: :json
    expect(response).to have_http_status(:conflict)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
    expect(provider.fast_model).to eq('SYNTHETIC concurrent change')
  end

  it 'requires an explicit model and never copies the chat model into synthesis' do
    patch endpoint, headers: headers, params: payload.deep_merge(speech: { model: nil }), as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'rejects truthy strings instead of silently enabling a charged service' do
    patch endpoint, headers: headers, params: payload.deep_merge(speech: { enabled: 'true' }), as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'rejects unrecognized fields without accepting browser capability or credential claims' do
    patch endpoint, headers: headers, params: payload.deep_merge(speech: { adapter: 'SYNTHETIC-browser-claim' }), as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
    ['SYNTHETIC invalid string', [], false].each do |malformed|
      patch endpoint, headers: headers, params: { speech: malformed, expected_revision: revision }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(provider.reload.settings).not_to have_key('institutional_speech')
    end
  end

  it 'does not infer speech from a custom chat-compatible provider' do
    provider.update!(provider_type: 'custom', base_url: 'https://api.openai.com')
    patch endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq('speech_adapter_unavailable')
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'does not enable an implemented adapter after its supported date' do
    travel_to(Time.zone.local(2027, 1, 6, 12))
    patch endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'allows an explicit disable without selecting a substitute provider or model' do
    patch endpoint, headers: headers, params: payload.deep_merge(speech: { enabled: false, model: nil }), as: :json
    expect(response).to have_http_status(:ok)
    expect(provider.reload.settings.fetch('institutional_speech')).to include('enabled' => false, 'model' => nil)
    expect(provider.default_provider).to be(false)
  end

  it 'refuses an ordinary agent even if they know a valid provider revision' do
    token = headers
    reviewed = payload
    member.update!(role: :agent)
    patch endpoint, headers: token, params: reviewed, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'revalidates native permissions when an administrator receives a restrictive custom role' do
    token = headers
    reviewed = payload
    account.enable_features!('custom_roles')
    role = CustomRole.create!(account: account, name: 'SYNTHETIC restricted voice administrator',
                              permissions: ['jrc_contact_center_view'])
    member.update!(custom_role: role)
    expect(member.reload.permissions).not_to include('administrator')

    patch endpoint, headers: token, params: reviewed, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
    expect(Audited.audit_class.where(auditable: provider, comment: JrcAi::SpeechSynthesis::ProviderSettings::COMMENT)).not_to exist
  end

  it 'denies every provider administration route for a restrictive administrator without mutating data' do
    token = headers
    original = provider.attributes.slice('name', 'active', 'default_provider', 'settings', 'status', 'last_validated_at')
    account.enable_features!('custom_roles')
    role = CustomRole.create!(account: account, name: 'SYNTHETIC restricted provider administration',
                              permissions: ['jrc_contact_center_view'])
    member.update!(custom_role: role)
    get '/api/v1/profile', headers: token
    expect(response).to have_http_status(:ok)
    native = response.parsed_body.fetch('accounts').find { |row| row.fetch('id') == account.id }
    expect(native.fetch('role')).to eq('administrator')
    expect(native.fetch('permissions')).not_to include('administrator')
    root = "/api/v1/accounts/#{account.id}/jrc_ai/providers"
    changes = { provider: { name: 'SYNTHETIC unexpected', provider_type: 'openai', default_model: 'SYNTHETIC chat', active: false } }
    operations = [[:get, root], [:get, "#{root}/#{provider.id}"], [:post, root], [:patch, "#{root}/#{provider.id}"],
                  [:post, "#{root}/#{provider.id}/validate_configuration"], [:post, "#{root}/#{provider.id}/make_default"],
                  [:delete, "#{root}/#{provider.id}"]]
    operations.each do |verb, path|
      # Rails JSON GET mutates shared headers with an HTTP-method override; only writes receive a body.
      body = %i[post patch].include?(verb) ? { params: changes, as: :json } : {}
      public_send(verb, path, headers: token, **body)
      expect(request.request_method).to eq(verb.to_s.upcase)
      expect(response).to have_http_status(:unauthorized), "#{verb.to_s.upcase} #{path}: #{response.status}"
    end
    expect(provider.reload.attributes.slice(*original.keys)).to eq(original)
    expect(account.jrc_ai_providers.count).to eq(1)
  end

  it 'rejects a voice namespace supplied through general provider creation even by a native administrator' do
    body = { name: 'SYNTHETIC unreviewed voice', provider_type: 'openai', default_model: 'SYNTHETIC chat',
             settings: { institutional_speech: { enabled: true, adapter: 'openai_speech_v1', model: 'tts-1' } } }
    expect do
      post "/api/v1/accounts/#{account.id}/jrc_ai/providers", headers: headers, params: { provider: body }, as: :json
    end.not_to(change { account.jrc_ai_providers.count })
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq('speech_configuration_requires_review')
  end

  it 'rejects general changes or removals of reviewed voice settings without overwriting other fields' do
    patch endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    approved = provider.reload.settings.fetch('institutional_speech')
    alternatives = [nil, false, approved.merge('enabled' => false), approved.merge('model' => 'tts-1')]
    alternatives.each do |replacement|
      changes = { provider: { default_model: 'SYNTHETIC unreviewed overwrite', settings: { institutional_speech: replacement } } }
      patch "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}", headers: headers, params: changes, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('speech_configuration_requires_review')
      expect(provider.reload.settings.fetch('institutional_speech')).to eq(approved)
      expect(provider.default_model).to eq('SYNTHETIC chat only')
    end
  end

  it 'preserves the reviewed voice namespace during unrelated edits and permits only an identical echo' do
    patch endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    approved = provider.reload.settings.fetch('institutional_speech')
    path = "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}"
    patch path, headers: headers, params: { provider: { settings: { usage_policy: 'provider' } } }, as: :json
    expect(response).to have_http_status(:ok)
    expect(provider.reload.settings).to eq('preserved' => { 'enabled' => true }, 'usage_policy' => 'provider',
                                           'institutional_speech' => approved)
    patch path, headers: headers, params: { provider: { settings: provider.settings.merge('additional' => 'SYNTHETIC unchanged voice') } },
                as: :json
    expect(response).to have_http_status(:ok)
    expect(provider.reload.settings.fetch('institutional_speech')).to eq(approved)
    expect(Audited.audit_class.where(auditable: provider, comment: JrcAi::SpeechSynthesis::ProviderSettings::COMMENT).count).to eq(1)
  end

  it 'revalidates a captured administrator authority directly inside the voice command' do
    reviewed = payload
    command = JrcAi::SpeechSynthesis::ProviderSettings.new(account: account, member: member, provider_id: provider.id)
    account.enable_features!('custom_roles')
    role = CustomRole.create!(account: account, name: 'SYNTHETIC voice service revocation', permissions: ['jrc_contact_center_view'])
    member.update!(custom_role: role)
    expect do
      command.call(input: reviewed.fetch(:speech).stringify_keys, expected_revision: reviewed.fetch(:expected_revision))
    end.to raise_error(Pundit::NotAuthorizedError)
    expect(provider.reload.settings).not_to have_key('institutional_speech')
  end

  it 'commits the existing local validation error without performing a live provider test' do
    provider.update!(api_key: nil)
    post "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}/validate_configuration", headers: headers
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to eq('Informe uma API Key.')
    expect(provider.reload).to have_attributes(status: 'error', last_error: 'Informe uma API Key.', last_validated_at: Time.current)
    expect(a_request(:post, %r{https://api\.openai\.com/})).not_to have_been_made
  end

  it 'preserves ordinary provider lifecycle actions and blank-key compatibility for an explicit native administrator' do
    root = "/api/v1/accounts/#{account.id}/jrc_ai/providers"
    body = { name: 'SYNTHETIC provider lifecycle', provider_type: 'openai', default_model: 'SYNTHETIC chat',
             api_key: 'synthetic-not-an-external-key', settings: { unrelated: true } }
    post root, headers: headers, params: { provider: body }, as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('id')
    path = "#{root}/#{id}"
    patch path, headers: headers, params: { provider: { name: 'SYNTHETIC renamed provider', api_key: '' } }, as: :json
    expect(response).to have_http_status(:ok)
    expect(JrcAi::Provider.find(id)).to have_attributes(name: 'SYNTHETIC renamed provider', api_key: 'synthetic-not-an-external-key')
    post "#{path}/make_default", headers: headers
    expect([response.status, response.parsed_body['default_provider'], response.parsed_body['active']]).to eq([200, true, true])
    get path, headers: headers
    expect([response.status, response.parsed_body['name']]).to eq([200, 'SYNTHETIC renamed provider'])
    delete path, headers: headers
    expect(response).to have_http_status(:no_content)
    expect(JrcAi::Provider.exists?(id)).to be(false)
  end

  it 'refuses a provider belonging to another account without disclosing its capabilities' do
    foreign = create(:account).jrc_ai_providers.create!(
      name: 'SYNTHETIC foreign provider', provider_type: 'openai', default_model: 'SYNTHETIC foreign chat'
    )
    patch "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{foreign.id}/speech_configuration",
          headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:not_found)
    expect(foreign.reload.settings).not_to have_key('institutional_speech')
  end

  it 'keeps the live model catalogue as a public authorized action alongside reviewed speech settings' do
    patch endpoint, headers: headers, params: payload, as: :json
    approved = provider.reload.settings
    catalogue = { models: [{ id: provider.default_model, name: 'SYNTHETIC confirmed model' }] }
    allow(JrcAi::ModelCatalogue).to receive(:fetch).and_return(catalogue)
    post "/api/v1/accounts/#{account.id}/jrc_ai/providers/model_catalogue",
         headers: headers, params: { id: provider.id, provider: { name: provider.name } }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('models').sole.fetch('id')).to eq(provider.default_model)
    expect(provider.reload.settings).to eq(approved)
    expect(response.body).not_to include(provider.api_key)
  end

  it 'validates confirmed models through the current account provider without replacing the voice namespace' do
    patch endpoint, headers: headers, params: payload, as: :json
    approved = provider.reload.settings
    catalogue = { models: [{ id: provider.default_model }] }
    allow(JrcAi::ModelCatalogue).to receive(:fetch).with(instance_of(JrcAi::Provider)).and_return(catalogue)
    post "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}/validate_configuration", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('live_test_performed' => true, 'inference_performed' => false)
    expect(provider.reload.status).to eq('configured')
    expect(provider.settings).to eq(approved)
  end

  it 'revalidates current administrator rights after a model catalogue read' do
    allow(JrcAi::ModelCatalogue).to receive(:fetch) do
      member.update!(role: :agent)
      { models: [{ id: provider.default_model }] }
    end
    post "/api/v1/accounts/#{account.id}/jrc_ai/providers/model_catalogue",
         headers: headers, params: { id: provider.id, provider: { name: provider.name } }, as: :json
    expect(JrcAi::ModelCatalogue).to have_received(:fetch).once
    expect(member.reload.role).to eq('agent')
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include(provider.default_model, provider.api_key)
  end
end
