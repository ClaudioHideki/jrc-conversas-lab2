require 'rails_helper'

RSpec.describe 'Call History API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:service) { instance_double(Hodupbx::CallHistoryService, call: { count: 1, calls: calls }) }
  let(:calls) do
    [{ id: '1', direction: 'outbound', status: 'answered', external_number: '11999999999' }]
  end

  before do
    create(:telephony_integration, account: account)
    create(:sip_credential, account: account, user: agent, history_enabled: true)
    allow(Hodupbx::CallHistoryService).to receive(:new).and_return(service)
  end

  it 'uses the authenticated agent call-history extension, never the SIP username' do
    credential = account.sip_credentials.find_by!(user: agent)
    expect(credential.sip_username).to eq('10081110')
    expect(credential.extension).to eq('1110')
    expect(credential.call_history_extension).to eq('1110')

    get api_v1_account_call_history_url(account_id: account.id),
        params: { start_date: '2026-08-01', end_date: '2026-08-06' },
        headers: agent.create_new_auth_token,
        as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('extension' => '1110', 'count' => 1)
    expect(response.parsed_body['summary']).to eq(
      'total' => 1,
      'answered' => 1,
      'unanswered' => 0
    )
    expect(Hodupbx::CallHistoryService).to have_received(:new).with(hash_including(extension: '1110'))
  end

  it 'rejects periods longer than 31 days' do
    get api_v1_account_call_history_url(account_id: account.id),
        params: { start_date: '2026-06-01', end_date: '2026-08-06' },
        headers: agent.create_new_auth_token,
        as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['error']).to eq('invalid_period')
  end

  it 'does not accept an extension override from the frontend' do
    get api_v1_account_call_history_url(account_id: account.id),
        params: { extension: '9999', number: '9999', user_id: create(:user, account: account).id },
        headers: agent.create_new_auth_token,
        as: :json

    expect(Hodupbx::CallHistoryService).to have_received(:new).with(hash_including(extension: '1110'))
  end

  it 'rejects another account before querying the telephony provider' do
    foreign_account = create(:account)
    get api_v1_account_call_history_url(account_id: foreign_account.id), headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(Hodupbx::CallHistoryService).not_to have_received(:new)
  end

  it 'does not borrow another operator extension when the authenticated operator has no configured credential' do
    other_agent = create(:user, account: account, role: :agent)
    get api_v1_account_call_history_url(account_id: account.id), headers: other_agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:forbidden)
    expect(response.parsed_body['error']).to eq('history_disabled')
    expect(Hodupbx::CallHistoryService).not_to have_received(:new)
  end

  it 'keeps the grant independent of SIP and revokes it before the next provider read' do
    credential = account.sip_credentials.find_by!(user: agent)
    credential.update!(enabled: false)
    headers = agent.create_new_auth_token
    get api_v1_account_call_history_url(account_id: account.id), headers: headers
    expect(response).to have_http_status(:ok)
    credential.update!(history_enabled: false)
    get api_v1_account_call_history_url(account_id: account.id), headers: headers
    expect(response).to have_http_status(:forbidden)
    expect(Hodupbx::CallHistoryService).to have_received(:new).once
  end

  it 'allows only a Super Admin to change the agent history permission' do
    account_admin = create(:user, account: account, role: :administrator)
    super_admin = create(:super_admin)
    create(:account_user, account: account, user: super_admin, role: :administrator)
    path = "/api/v1/accounts/#{account.id}/sip_credentials/#{agent.id}"
    credential = account.sip_credentials.find_by!(user: agent)

    patch path, params: { sip_credential: { history_enabled: false } }, headers: account_admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:forbidden)
    expect(credential.reload).to be_history_enabled

    headers = super_admin.create_new_auth_token
    patch path, params: { sip_credential: { history_enabled: false } }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(credential.reload).not_to be_history_enabled

    patch path, params: { sip_credential: { history_enabled: true } }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(credential.reload).to be_history_enabled
  end

  it 'serves a protected Hodu recording without exposing the origin and revokes its reference' do
    recording_url = 'https://pbx.example.test/protected.wav?signature=synthetic'
    calls.first.merge!(started_at: Time.current.iso8601, recording_url: recording_url)
    audio = Struct.new(:tempfile, :content_type).new(StringIO.new('fixture'), 'audio/wav')
    allow(SafeFetch).to receive(:fetch).with(recording_url, hash_including(require_https: true)).and_yield(audio)
    headers = agent.create_new_auth_token
    path = api_v1_account_call_history_url(account_id: account.id)

    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(recording_url)
    reference = response.parsed_body.fetch('calls').first.fetch('recording_reference')
    recording_path = "#{path}/hodu-#{reference}/recording"

    get recording_path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.body).to eq('fixture')

    account.sip_credentials.find_by!(user: agent).update!(history_enabled: false)
    get recording_path, headers: headers
    expect(response).to have_http_status(:forbidden)
    expect(SafeFetch).to have_received(:fetch).once
  end

  it 'refuses reading or analyzing a call absent from the authenticated operator history' do
    allow(JrcVoiceQuality::SupabaseClient).to receive(:new).and_call_original
    allow(JrcVoiceQuality::Processor).to receive(:new).and_call_original
    path = "/api/v1/accounts/#{account.id}/call_quality_analyses"
    params = { call: { id: 'foreign-call', extension: '9999', recording_url: 'https://invalid.example/recording' } }
    get path, params: params, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
    post path, params: params, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
    expect(Hodupbx::CallHistoryService).to have_received(:new).with(hash_including(extension: '1110')).twice
    expect(JrcVoiceQuality::SupabaseClient).not_to have_received(:new)
    expect(JrcVoiceQuality::Processor).not_to have_received(:new)
  end
end
