# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Call Center extensions', type: :request do
  let(:account) { create(:account) }
  let(:supervisor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:agent) { create(:user, :contact_center_eligible, account: account, role: :agent) }
  let(:member) { account.account_users.find_by!(user: agent) }
  let(:supervisor_member) { account.account_users.find_by!(user: supervisor) }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, code: 'SAC', name: 'SAC', kind: 'sac') }
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'Q1', name: 'Fila 1') }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/supervisor/extensions" }
  let(:headers) { supervisor.create_new_auth_token }

  before do
    account.enable_features!('jrc_contact_center')
    account.jrc_crm_user_business_units.create!(user: supervisor, scope: 'GROUP', structure_managed: true)
    create(:telephony_integration, account: account)
    create(:sip_credential, account: account, user: agent, history_enabled: true)
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member, role: 'agent')
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: supervisor_member, role: 'supervisor')
  end

  it 'lists only the agents in the supervisors active queues and denies ordinary agents' do
    other_agent = create(:user, :contact_center_eligible, account: account, role: :agent)
    other_queue = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'Q2', name: 'Fila 2')
    JrcContactCenter::QueueMembership.create!(account: account, queue: other_queue,
                                             account_user: account.account_users.find_by!(user: other_agent))

    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('agents')).to contain_exactly(
      hash_including('id' => member.id.to_s, 'extension' => '1110', 'state' => nil, 'history_available' => true)
    )
    get path, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
  end

  it 'scopes the selected agent on every request and omits audio references' do
    provider = instance_double(Hodupbx::CallHistoryService, call: {
                                 calls: [{ id: '1', status: 'answered', started_at: Time.current.iso8601,
                                           recording_url: 'https://pbx.example.test/protected.wav' }]
                               })
    allow(Hodupbx::CallHistoryService).to receive(:new).and_return(provider)
    get "#{path}/#{member.id}/history", headers: headers, params: { extension: '9999', user_id: supervisor.id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('extension' => '1110', 'count' => 1)
    expect(response.body).not_to include('protected.wav')
    expect(response.parsed_body.dig('calls', 0, 'recording_reference')).to be_nil

    get "#{path}/#{supervisor_member.id}/history", headers: headers
    expect(response).to have_http_status(:not_found)
    JrcContactCenter::QueueMembership.find_by!(account_user: supervisor_member).update!(active: false)
    get "#{path}/#{member.id}/history", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(Hodupbx::CallHistoryService).to have_received(:new).with(hash_including(extension: '1110')).once
  end
end
