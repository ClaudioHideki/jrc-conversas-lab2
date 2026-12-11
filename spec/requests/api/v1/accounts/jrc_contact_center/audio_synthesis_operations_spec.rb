# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Native institutional synthesis uses actual storage and current authority', type: :request do
  self.use_transactional_tests = false
  include_context 'with an institutional synthesis request'

  let(:headers) { actor.create_new_auth_token }

  it 'generates, previews exact native bytes and saves one inspected immutable library version' do
    base = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis"
    post base, headers: headers, params: { unit_id: unit.id, institutional_speech_key: key, institutional_speech_parameters: parameters }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('state' => 'ready', 'output_sha256' => Digest::SHA256.hexdigest(bytes))
    get "#{base}/#{key}/preview", headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    expect(response.body.b).to eq(bytes)
    post "#{base}/#{key}/save", headers: headers, params: { unit_id: unit.id, asset: { name: 'SYNTHETIC saved Nico' } }, as: :json
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.fetch('received_version')).to include('source_kind' => 'nico_synthesis', 'sha256' => Digest::SHA256.hexdigest(bytes))
    expect(JrcContactCenter::AudioVersion.where(account: account).sole.latest_inspection.ready?).to be(true)
  end

  it 'replays the same save without another version, asset, source or provider call' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}/save"
    payload = { unit_id: unit.id, asset: { name: 'SYNTHETIC saved once' } }
    post endpoint, headers: headers, params: payload, as: :json
    first = response.parsed_body.fetch('received_version').fetch('id')
    post endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.fetch('received_version').fetch('id')).to eq(first)
    expect(JrcContactCenter::AudioVersion.where(account: account).count).to eq(1)
    expect(JrcContactCenter::AudioAsset.where(account: account).count).to eq(1)
    expect(JrcContactCenter::AudioSynthesisVersion.where(audio_synthesis_request: record).count).to eq(1)
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'rejects changed save metadata under the already accepted receipt' do
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}/save"
    post endpoint, headers: headers, params: { unit_id: unit.id, asset: { name: 'SYNTHETIC first title' } }, as: :json
    expect(response).to have_http_status(:created)
    post endpoint, headers: headers, params: { unit_id: unit.id, asset: { name: 'SYNTHETIC different title' } }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('institutional_audio_upload_key_conflict')
    expect(JrcContactCenter::AudioAsset.where(account: account).sole.name).to eq('SYNTHETIC first title')
  end

  it 'replaces only a reviewed native asset version while preserving its original bytes' do
    original = JrcContactCenter::AudioUploads.new(access: JrcContactCenter::AudioLibraryAccess.new(context: context))
                                             .create!(unit_id: unit.id, key: key, file: upload,
                                                      attributes: { name: 'SYNTHETIC original library asset' })
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}/save"
    payload = { unit_id: unit.id, asset_id: original.audio_asset_id }
    post endpoint, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:precondition_required)
    expect(response.parsed_body.fetch('error')).to eq('configuration_revision_required')
    post endpoint, headers: headers, params: payload.merge(expected_revision: '0' * 64), as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('stale_configuration_revision')
    expect(JrcContactCenter::AudioVersion.where(audio_asset_id: original.audio_asset_id).count).to eq(1)
    expected = JrcContactCenter::AudioAssetRevision.token(original.audio_asset, version: original)
    post endpoint, headers: headers, params: payload.merge(expected_revision: expected), as: :json
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.fetch('received_version')).to include('number' => 2, 'source_kind' => 'nico_synthesis')
    expect(original.reload.blob.download).to eq(bytes)
    expect(JrcContactCenter::AudioVersion.where(audio_asset_id: original.audio_asset_id).order(:number).pluck(:source_kind))
      .to eq(%w[user_upload nico_synthesis])
  end

  it 'denies another current unit instead of borrowing its provider or returning a descriptor' do
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis"
    post endpoint, headers: headers,
                   params: { unit_id: units.last.id, institutional_speech_key: key, institutional_speech_parameters: parameters }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'denies a foreign unit even if the caller knows its identifier' do
    other = create(:account)
    foreign = JrcContactCenter::Unit.create!(account: other, code: 'FOREIGN', name: 'SYNTHETIC foreign', kind: 'sac')
    post(
      "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis",
      headers: headers,
      params: { unit_id: foreign.id, institutional_speech_key: key, institutional_speech_parameters: parameters },
      as: :json
    )
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(foreign.name)
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'rejects a caller-selected model or provider instead of using an unapproved configuration' do
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis"
    post endpoint, headers: headers,
                   params: { unit_id: unit.id, institutional_speech_key: key,
                             institutional_speech_parameters: parameters.merge('model' => 'SYNTHETIC forged model') }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('speech_input_invalid')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'rejects scalar input and unknown root fields through the typed native body contract' do
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis"
    post endpoint, headers: headers, params: { unit_id: unit.id, institutional_speech_key: key, institutional_speech_parameters: 'SYNTHETIC scalar' },
                   as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('speech_input_invalid')
    post endpoint, headers: headers,
                   params: { unit_id: unit.id, institutional_speech_key: key, institutional_speech_parameters: parameters, provider_id: provider.id },
                   as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('invalid_institutional_audio')
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'rejects an unapproved voice before creating a request or calling the provider' do
    post(
      "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis",
      headers: headers,
      params: {
        unit_id: unit.id, institutional_speech_key: key,
        institutional_speech_parameters: parameters.merge('voice' => 'SYNTHETIC unavailable voice')
      },
      as: :json
    )
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('speech_input_invalid')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'does not accept uploaded bytes labelled Nico through the generic upload endpoint' do
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_assets"
    post endpoint, headers: headers, params: { unit_id: unit.id, asset: { name: 'SYNTHETIC forged origin' }, file: upload,
                                               idempotency_key: key, source_kind: 'nico_synthesis' }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('invalid_institutional_audio_source')
    expect(JrcContactCenter::AudioVersion.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'withdraws preview and save after the native configuration permission is revoked' do
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    member.custom_role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_audit])
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}"
    get "#{endpoint}/preview", headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:unauthorized)
    post "#{endpoint}/save", headers: headers, params: { unit_id: unit.id, asset: { name: 'SYNTHETIC denied save' } }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(JrcContactCenter::AudioVersion.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'withdraws draft reads after the native business-unit coverage is revoked' do
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}", headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(parameters['text'])
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'refuses another eligible editor access to an unsaved personal synthesis receipt' do
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    other = create(:user, :contact_center_eligible, account: account)
    account.account_users.find_by!(user: other).update!(custom_role: member.custom_role)
    account.jrc_crm_user_business_units.create!(user: other, scope: 'BUSINESS_UNIT', company: company,
                                                business_unit_id: unit.settings.fetch('business_unit_id'), active: true, structure_managed: true)
    token = other.create_new_auth_token
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/configuration", headers: token, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}", headers: token, params: { unit_id: unit.id }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(parameters['text'])
  end

  it 'does not grant AI administration to the native audio editor performing synthesis' do
    get '/api/v1/profile', headers: headers
    own = response.parsed_body.fetch('accounts').find { |row| row.fetch('id') == account.id }
    expect(own.fetch('permissions')).not_to include('administrator')
    post(
      "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis",
      headers: headers,
      params: { unit_id: unit.id, institutional_speech_key: key, institutional_speech_parameters: parameters },
      as: :json
    )
    expect(response).to have_http_status(:ok)
    get "/api/v1/accounts/#{account.id}/jrc_ai/providers", headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'cancels a ready draft without creating or publishing a library version' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    blob_id = record.blob_id
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}"
    delete endpoint, headers: headers, params: { unit_id: unit.id }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('state' => 'cancelled', 'input_parameters' => {})
    expect(ActiveStorage::Blob.exists?(blob_id)).to be(false)
    get "#{endpoint}/preview", headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::AudioVersion.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'keeps a failed save recoverable without another generation or losing the ready draft' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_synthesis/#{key}/save"
    post endpoint, headers: headers, params: { unit_id: unit.id, asset: { name: '' } }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(record.reload.state).to eq('ready')
    expect(record.blob.download).to eq(bytes)
    post endpoint, headers: headers, params: { unit_id: unit.id, asset: { name: 'SYNTHETIC corrected title' } }, as: :json
    expect(response).to have_http_status(:created)
    expect(record.reload.state).to eq('saved')
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'uses the same authorized library filters for generated and legacy uploaded versions' do
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    generated = JrcContactCenter::AudioSynthesisSave.new(context: context).call(
      unit_id: unit.id, key: key, attributes: { name: 'SYNTHETIC generated filter' }
    )
    manual = JrcContactCenter::AudioUploads.new(access: JrcContactCenter::AudioLibraryAccess.new(context: context)).create!(
      unit_id: unit.id, key: 'synthetic-manual-filter-0002', file: upload, attributes: { name: 'SYNTHETIC manual filter' }
    )
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_assets"
    get endpoint, headers: headers, params: { unit_id: unit.id, source_kind: 'nico_synthesis' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').map { |row| row.fetch('id') }).to eq([generated.audio_asset_id.to_s])
    get endpoint, headers: headers, params: { unit_id: unit.id, source_kind: 'user_upload' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').map { |row| row.fetch('id') }).to eq([manual.audio_asset_id.to_s])
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end
end
