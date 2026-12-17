require 'rails_helper'

RSpec.describe 'JRC Meet meetings', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:headers) { agent.create_new_auth_token }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_meetings" }
  let(:meet_origin) { 'https://meet.example.test' }
  let(:service_secret) { 'local-request-test-secret' }

  around do |example|
    with_modified_env JRC_MEET_ACCOUNT_ID: account.id.to_s, JRC_MEET_ORIGIN: meet_origin, JRC_MEET_SERVICE_SECRET: service_secret do
      example.run
    end
  end

  it 'creates a room as the signed-in agent, ignoring actor values supplied by the browser' do
    request_id = SecureRandom.uuid
    upstream = stub_request(:post, "#{meet_origin}/api/integrations/jrconversa/meetings").with do |request|
      body = JSON.parse(request.body)
      timestamp = request.headers.fetch('X-Jrc-Timestamp')
      expected_signature = OpenSSL::HMAC.hexdigest('SHA256', service_secret, "#{timestamp}:POST:#{request.uri.path}:#{request.body}")
      expect(request.headers.fetch('X-Jrc-Signature')).to eq(expected_signature)
      expect(body).to include(
        'account_id' => account.id.to_s, 'source_type' => 'agent_dashboard', 'source_id' => agent.id.to_s,
        'actor' => { 'id' => agent.id.to_s, 'name' => agent.name },
        'request_id' => request_id, 'room_name' => 'Reunião', 'access_code' => '839261', 'allow_guest_start' => false
      )
      true
    end.to_return(status: 200, body: { guest_url: "#{meet_origin}/join/guest-token" }.to_json)

    post path, params: { request_id: request_id, room_name: 'Reunião', access_code: '839261', allow_guest_start: false, actor: { id: '9999' } },
               headers: headers, as: :json

    expect(response).to have_http_status(:created)
    expect(response.headers['Cache-Control']).to eq('no-store')
    expect(response.parsed_body).to eq('guest_url' => "#{meet_origin}/join/guest-token")
    expect(upstream).to have_been_requested.once
  end

  it 'rejects a signed-in user with no membership in the requested account' do
    outsider = create(:user, account: create(:account), role: :agent)
    get path, headers: outsider.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'returns only the moderator link after launch and rejects a redirect to a different host' do
    id = SecureRandom.uuid
    upstream = stub_request(:post, "#{meet_origin}/api/integrations/jrconversa/meetings/#{id}/start")
               .to_return(status: 200, body: { moderator_url: "#{meet_origin}/engine/?access_token=synthetic" }.to_json)
               .then.to_return(status: 200, body: { moderator_url: 'https://wrong.example.test/engine/?access_token=synthetic' }.to_json)
    post "#{path}/#{id}/start", headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.keys).to eq(['moderator_url'])
    post "#{path}/#{id}/start", headers: headers, as: :json
    expect(response).to have_http_status(:service_unavailable)
    expect(upstream).to have_been_requested.twice
  end
end
