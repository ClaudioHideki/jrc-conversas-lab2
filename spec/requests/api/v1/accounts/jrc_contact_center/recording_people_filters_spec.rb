# frozen_string_literal: true

require 'rails_helper'
require 'csv'

RSpec.describe 'Native recording last-attendant and current queue-team filters', :pabx, type: :request do
  include_context 'with native authorized quality review source'

  let(:headers) { actor.create_new_auth_token }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings" }
  let(:other) { create(:user, account: account, name: 'SYNTHETIC non-attendant') }
  let(:other_member) { account.account_users.find_by!(user: other) }
  let(:team) { create(:team, account: account, name: 'SYNTHETIC current queue team') }
  let(:metric_reader) { instance_double(JrcVoiceQuality::AnalysisMetricReader, call: {}) }

  before do
    allow(JrcVoiceQuality::AnalysisMetricReader).to receive(:new).and_return(metric_reader)
  end

  it 'searches only last attendants in authorized recordings and never becomes an account user directory' do
    other
    get "#{path}/attendants", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to eq([{ 'id' => member.id.to_s, 'name' => actor.name }])
    expect(response.parsed_body.fetch('meta')).to include('total' => 1, 'per_page' => 20)
    expect(response.headers.fetch('Cache-Control')).to include('no-store')
    get "#{path}/attendants", headers: headers, params: { q: other.name }
    expect(response.parsed_body.fetch('items')).to eq([])
    get path, headers: headers
    expect(response.parsed_body.fetch('items').sole.fetch('attendant')).to eq('id' => member.id.to_s, 'name' => actor.name)
  end

  it 'selects the last identified attendant rather than any participant and ignores a later unidentified leg' do
    JrcContactCenter::CallLeg.create!(account: account, call_session: source_call, account_user: other_member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: source_call.started_at + 1.second)
    JrcContactCenter::CallLeg.create!(account: account, call_session: source_call, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: source_call.started_at + 2.seconds)
    get path, headers: headers, params: { attendant_id: member.id }
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
    get path, headers: headers, params: { attendant_id: other_member.id }
    expect(response.parsed_body.fetch('items').sole.fetch('id')).to eq(record.id.to_s)
    expect(response.parsed_body.fetch('items').sole.fetch('attendant')).to eq('id' => other_member.id.to_s, 'name' => other.name)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/call_sessions/#{source_call.id}", headers: headers
    expect(response.parsed_body.fetch('item').fetch('attendant').fetch('id')).to eq(other_member.id)
    get "#{path}/attendants", headers: headers
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([other_member.id.to_s])
  end

  it 'uses the native last-ID tie break and keeps unidentified calls out of personal scope' do
    JrcContactCenter::CallLeg.create!(account: account, call_session: source_call, account_user: other_member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: source_call.started_at)
    get path, headers: headers, params: { attendant_id: member.id }
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
    get path, headers: headers, params: { attendant_id: other_member.id }
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(1)
    expect(response.parsed_body.fetch('items').sole.fetch('attendant')).to eq('id' => other_member.id.to_s, 'name' => other.name)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/call_sessions/#{source_call.id}", headers: headers
    expect(response.parsed_body.fetch('item').fetch('attendant').fetch('id')).to eq(other_member.id)
    source_call.legs.find_each { |leg| leg.update!(account_user: nil) }
    get path, headers: headers
    expect(response.parsed_body.fetch('items')).to be_empty
    role.update!(permissions: role.permissions + ['jrc_contact_center_supervise'])
    get path, headers: headers
    expect(response.parsed_body.fetch('items').sole.fetch('attendant')).to be_nil
    expect(response.body).not_to include(other.name, actor.email)
  end

  it 'does not disclose membership or return recordings for foreign or nonexistent opaque attendant IDs' do
    foreign = create(:user, account: create(:account), name: 'SYNTHETIC foreign attendant')
    [foreign.account_users.sole.id, 9_223_372_036_854_775_807].each do |id|
      get path, headers: headers, params: { attendant_id: id.to_s }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to eq([])
      expect(response.body).not_to include(foreign.name)
    end
  end

  it 'uses current explicit queue links without rewriting an old call or inferring a team from shared members' do
    member.update!(role: :administrator)
    role.update!(permissions: JrcContactCenter::ModulePolicy::PERMISSIONS)
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'GROUP', active: true, structure_managed: true)
    account.jrc_crm_team_scopes.create!(team: team, scope: 'GROUP', active: true)
    link = JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queue)
    original = source_call.attributes
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/context", headers: headers
    expect(response.parsed_body.fetch('capabilities').fetch('recording_team_filter')).to be(true)
    get path, headers: headers, params: { team_id: team.id }
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(1)
    link.destroy!
    get path, headers: headers, params: { team_id: team.id }
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
    expect(source_call.reload.attributes).to eq(original)
    expect(TeamMember.where(team: team)).to be_empty
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'retains independent native team-link authorization even for a nominal administrator' do
    member.update!(role: :administrator)
    JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queue)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/context", headers: headers
    expect(response.parsed_body.fetch('capabilities').fetch('recording_team_filter')).to be(false)
    get path, headers: headers, params: { team_id: team.id }
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
    expect(metric_reader).not_to have_received(:call)
  end

  it 'applies the same last-attendant criteria to native lists quality denominators and the authorized metadata CSV' do
    role.update!(permissions: role.permissions + ['jrc_contact_center_reports'])
    get path, headers: headers, params: { attendant_id: member.id }
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    get "#{path}/quality_report", headers: headers, params: { attendant_id: member.id }
    expect(response.parsed_body.fetch('quality_summary')).to include('universe' => 1, 'analyzed' => 0, 'without_analysis' => 1)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/reports/recordings/export", headers: headers, params: { attendant_id: member.id }
    expect(response).to have_http_status(:ok)
    expect(CSV.parse(response.body).drop(1).map(&:first)).to eq([record.id.to_s])
    expect(response.headers.fetch('X-Content-SHA256')).to eq(Digest::SHA256.hexdigest(response.body))
  end

  it 'rechecks the current recording permission before returning any attendant names' do
    get "#{path}/attendants", headers: headers
    expect(response).to have_http_status(:ok)
    role.update!(permissions: ['jrc_contact_center_view'])
    get "#{path}/attendants", headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
    expect(response.body).not_to include(actor.name)
    get path, headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
    expect(response.body).not_to include(actor.name)
  end
end
