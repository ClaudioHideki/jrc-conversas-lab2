# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Consolidated native telephony authority boundaries', type: :request do
  include PabxHelpers

  let(:account) { create(:account, name: 'SYNTHETIC native telephony boundaries') }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:company) { account.master_companies.create!(name: 'SYNTHETIC issuer', relationship_type: 'internal') }
  let(:first_unit) { account.jrc_crm_business_units.create!(name: 'SYNTHETIC unit A', code: 'A', operating_company: company) }
  let(:second_unit) { account.jrc_crm_business_units.create!(name: 'SYNTHETIC unit B', code: 'B', operating_company: company) }
  let(:coverage) { account.jrc_crm_user_business_units.create!(user: actor, scope: 'GROUP', structure_managed: true) }
  let(:monitor_path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/pabx_monitor" }

  before do
    account.enable_features!('jrc_contact_center', 'jrc_crm')
    first_unit
    second_unit
    member
    coverage
  end

  def restrict_to_first_unit!
    coverage.update!(scope: 'BUSINESS_UNIT', business_unit: first_unit, company: company)
  end

  it 'denies an account-wide provider monitor for a unit-restricted supervisor before querying the provider' do
    restrict_to_first_unit!
    snapshot = instance_double(Pabx::MonitorSnapshot, call: { status: 'not_configured' })
    allow(Pabx::MonitorSnapshot).to receive(:new).and_return(snapshot)
    get monitor_path, headers: headers
    expect(Pabx::MonitorSnapshot).not_to have_received(:new)
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('agents')
  end

  it 'preserves the native account-wide monitor for an explicitly authorized Group actor' do
    snapshot = instance_double(Pabx::MonitorSnapshot, call: { status: 'not_configured' })
    allow(Pabx::MonitorSnapshot).to receive(:new).with(instance_of(Account)).and_return(snapshot)
    get monitor_path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('status' => 'not_configured', 'account_id' => account.id.to_s)
  end

  it 'does not expose a provider snapshot after corporate coverage is narrowed during the read' do
    snapshot = instance_double(Pabx::MonitorSnapshot)
    allow(Pabx::MonitorSnapshot).to receive(:new).and_return(snapshot)
    allow(snapshot).to receive(:call) do
      restrict_to_first_unit!
      { status: 'ok', agents: [{ name: 'SYNTHETIC denied unit colleague' }], observed_at: Time.current.iso8601 }
    end
    get monitor_path, headers: headers
    expect(snapshot).to have_received(:call).once
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include('SYNTHETIC denied unit colleague')
  end

  it 'does not return Hodu history after the native personal grant is withdrawn during the provider read' do
    create(:telephony_integration, account: account)
    credential = create(:sip_credential, account: account, user: actor, history_enabled: true)
    service = instance_double(Hodupbx::CallHistoryService)
    allow(Hodupbx::CallHistoryService).to receive(:new).and_return(service)
    allow(service).to receive(:call) do
      credential.update!(history_enabled: false)
      { count: 1, calls: [{ id: 'SYNTHETIC withdrawn history', external_number: 'SYNTHETIC private recipient' }] }
    end
    get api_v1_account_call_history_url(account_id: account.id), headers: headers
    expect(service).to have_received(:call).once
    expect(response).to have_http_status(:forbidden)
    expect(response.body).not_to include('SYNTHETIC private recipient')
    expect(response.parsed_body).not_to have_key('calls')
  end

  def native_queue(code, business_unit)
    operational = JrcContactCenter::Unit.create!(
      account: account, name: "SYNTHETIC #{code}", code: code, kind: 'sac',
      settings: { issuer_company_id: company.id, business_unit_id: business_unit.id }
    )
    JrcContactCenter::Queue.create!(
      account: account, unit: operational, name: "SYNTHETIC #{code}", code: code,
      service_kind: 'sac', strategy: 'round_robin'
    )
  end

  def link_agent(queue, user)
    target = account.account_users.find_by!(user: user)
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member, role: 'supervisor')
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: target, role: 'agent')
    target
  end

  it 'intersects current supervised queue memberships with native corporate coverage' do
    first = create(:user, :contact_center_eligible, account: account)
    second = create(:user, :contact_center_eligible, account: account)
    first_member = link_agent(native_queue('QUEUE_A', first_unit), first)
    second_member = link_agent(native_queue('QUEUE_B', second_unit), second)
    supervisor = JrcContactCenter::SupervisedAgents.new(account: account, supervisor: member)
    expect(supervisor.relation).to contain_exactly(first_member, second_member)
    restrict_to_first_unit!
    expect(supervisor.relation).to contain_exactly(first_member)
  end

  it 'does not preserve supervised access after the current Call Center eligibility is revoked' do
    target = create(:user, :contact_center_eligible, account: account)
    target_member = link_agent(native_queue('QUEUE_REVOKED', first_unit), target)
    supervisor = JrcContactCenter::SupervisedAgents.new(account: account, supervisor: member)
    expect(supervisor.relation).to contain_exactly(target_member)
    JrcContactCenter::AccessGrant.find_by!(account_user: member, account: account).update!(eligible: false)
    expect(supervisor.relation).to be_empty
  end

  it 'does not return supervised history after corporate coverage is withdrawn during the provider read' do
    target = create(:user, :contact_center_eligible, account: account)
    target_member = link_agent(native_queue('QUEUE_HISTORY', second_unit), target)
    create(:telephony_integration, account: account)
    create(:sip_credential, account: account, user: target, history_enabled: true)
    service = instance_double(Hodupbx::CallHistoryService)
    allow(Hodupbx::CallHistoryService).to receive(:new).and_return(service)
    allow(service).to receive(:call) do
      restrict_to_first_unit!
      { count: 1, calls: [{ id: 'SYNTHETIC supervised history', external_number: 'SYNTHETIC denied supervised recipient' }] }
    end
    path = Rails.application.routes.url_helpers.url_for(
      controller: 'api/v1/accounts/call_history', action: 'supervised', account_id: account.id,
      member_id: target_member.id, only_path: true
    )
    get path, headers: headers
    expect(service).to have_received(:call).once
    expect(response).to have_http_status(:forbidden)
    expect(response.body).not_to include('SYNTHETIC denied supervised recipient')
    expect(response.parsed_body).not_to have_key('calls')
  end

  it 'does not offer unpartitioned legacy history to a unit-restricted supervisor' do
    target = create(:user, :contact_center_eligible, account: account)
    target_member = link_agent(native_queue('QUEUE_LOCAL_HISTORY', first_unit), target)
    restrict_to_first_unit!
    expect(Hodupbx::CallHistoryService).not_to receive(:new)
    path = Rails.application.routes.url_helpers.url_for(
      controller: 'api/v1/accounts/call_history', action: 'supervised', account_id: account.id,
      member_id: target_member.id, only_path: true
    )
    get path, headers: headers
    expect(response).to have_http_status(:forbidden)
    expect(response.parsed_body).not_to have_key('calls')
  end

  it 'revalidates the personal grant after the actual stored-CDR SQL returns' do
    integration = create(
      :telephony_integration,
      account: account, pabx_settings: pabx_settings(sync_enabled: false),
      pabx_username: 'synthetic-user', pabx_password: 'synthetic-password'
    )
    credential = create(
      :sip_credential,
      account: account, user: actor, extension: '1410',
      call_history_extension: '1410', history_enabled: true
    )
    attributes = Pabx::Contract.new(Pabx::Settings.new(integration)).normalize(pabx_row)
    record = TelephonyCallRecord.create!(
      attributes.merge(account: account, provider: 'pabx_v1', external_tenant: '8', synced_at: Time.current,
                       started_at: credential.history_authorized_at + 1.second)
    )
    revoked = false
    observer = lambda do |*event|
      sql = event.last.fetch(:sql)
      next if revoked || !sql.match?(/\A\s*SELECT/i) || sql.exclude?('"telephony_call_records"')

      revoked = true
      credential.update!(history_enabled: false)
    end
    ActiveSupport::Notifications.subscribed(observer, 'sql.active_record') do
      period = { start_date: credential.history_authorized_at.to_date.iso8601,
                 end_date: record.started_at.to_date.iso8601, time_zone: 'UTC' }
      get api_v1_account_call_history_url(account_id: account.id), headers: headers, params: period
    end
    expect(revoked).to be(true)
    expect(response).to have_http_status(:forbidden)
    expect(response.parsed_body).not_to have_key('calls')
  end

  it 'keeps the scoped supervisor roster usable while disabling unmapped global history' do
    target = create(:user, :contact_center_eligible, account: account)
    target_member = link_agent(native_queue('QUEUE_SCOPED_ROSTER', first_unit), target)
    create(:telephony_integration, account: account)
    create(:sip_credential, account: account, user: target, history_enabled: true)
    restrict_to_first_unit!
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/supervisor/extensions", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('agents').pluck('id')).to eq([target_member.id.to_s])
    expect(response.parsed_body.fetch('agents').sole.fetch('history_available')).to be(false)
  end

  it 'drops optional quality data when its explicit permission is revoked during the native read' do
    create(:telephony_integration, account: account)
    create(:sip_credential, account: account, user: actor, history_enabled: true)
    grant = JrcContactCenter::AccessGrant.find_by!(account_user: member, account: account)
    grant.update!(allowed: JrcContactCenter::ModulePolicy::PERMISSIONS)
    call = { id: 'SYNTHETIC quality call', unique_id: 'synthetic-quality', external_number: 'SYNTHETIC recipient' }
    call_id = JrcVoiceQuality.call_id_for(call)
    expect(call_id).to be_present
    history = instance_double(Hodupbx::CallHistoryService, call: { count: 1, calls: [call] })
    allow(Hodupbx::CallHistoryService).to receive(:new).and_return(history)
    quality = instance_double(JrcVoiceQuality::SupabaseClient)
    allow(JrcVoiceQuality::SupabaseClient).to receive(:new).and_return(quality)
    allow(quality).to receive(:find_analyses_by_call_ids) do
      grant.update!(denied: ['jrc_contact_center_recordings_view'])
      { call_id => { transcript: 'SYNTHETIC withdrawn quality transcript' } }
    end
    get api_v1_account_call_history_url(account_id: account.id), headers: headers
    expect(quality).to have_received(:find_analyses_by_call_ids).once
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('SYNTHETIC withdrawn quality transcript')
    expect(response.parsed_body.fetch('calls').sole).not_to have_key('quality_analysis')
  end

  def native_roster_targets
    first = create(:user, :contact_center_eligible, account: account)
    second = create(:user, :contact_center_eligible, account: account)
    first_member = link_agent(native_queue('QUEUE_CURRENT_A', first_unit), first)
    second_member = link_agent(native_queue('QUEUE_CURRENT_B', second_unit), second)
    create(:telephony_integration, account: account)
    [first, second].zip(%w[1411 1412]).each do |person, extension|
      create(:sip_credential, account: account, user: person, extension: extension, call_history_extension: extension,
                              username: "1008#{extension}", history_enabled: true)
    end
    [first_member, second_member]
  end

  def during_roster_read(mutation, &request)
    observed = false
    observer = lambda do |*event|
      sql = event.last.fetch(:sql)
      next if observed || !sql.match?(/\A\s*SELECT/i)
      next unless sql.include?('"sip_credentials"') && sql.include?('"jrc_contact_center_queue_memberships"')

      observed = true
      mutation.call
    end
    ActiveSupport::Notifications.subscribed(observer, 'sql.active_record', &request)
    observed
  end

  it 'removes unauthorized roster members after coverage changes during the actual credential read' do
    first_member, second_member = native_roster_targets
    observed = during_roster_read(-> { restrict_to_first_unit! }) do
      get "/api/v1/accounts/#{account.id}/jrc_contact_center/supervisor/extensions", headers: headers
    end
    expect(observed).to be(true)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('agents').pluck('id')).to eq([first_member.id.to_s])
    expect(response.parsed_body.fetch('agents').pluck('id')).not_to include(second_member.id.to_s)
    expect(response.parsed_body.fetch('agents').sole.fetch('history_available')).to be(false)
  end

  it 'denies the roster after supervision eligibility changes during the actual credential read' do
    native_roster_targets
    grant = JrcContactCenter::AccessGrant.find_by!(account_user: member, account: account)
    observed = during_roster_read(-> { grant.update!(eligible: false) }) do
      get "/api/v1/accounts/#{account.id}/jrc_contact_center/supervisor/extensions", headers: headers
    end
    expect(observed).to be(true)
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('agents')
  end

  context 'with authorized metadata from actual native stored recordings' do
    let(:metadata_integration) do
      create(
        :telephony_integration,
        account: account, pabx_settings: pabx_settings(recording_lookup: 'link', sync_enabled: false),
        pabx_username: 'synthetic-user', pabx_password: 'synthetic-password'
      )
    end
    let(:metadata_credential) do
      create(:sip_credential, account: account, user: actor, extension: '1410', call_history_extension: '1410', history_enabled: true)
    end
    let(:metadata_record) do
      TelephonyCallRecord.create!(
        account: account, provider: 'pabx_v1', external_tenant: '8', extension: '1410', external_unique_id: 'synthetic-metadata-revocation',
        started_at: metadata_credential.history_authorized_at + 1.second, synced_at: Time.current, has_recording: true,
        recording_reference: '/var/spool/asterisk/monitor/8/synthetic-metadata.wav'
      )
    end
    let(:metadata_path) { "/api/v1/accounts/#{account.id}/call_history/#{metadata_record.id}/recording_metadata" }

    before do
      metadata_integration
      metadata_record
      grant = JrcContactCenter::AccessGrant.find_by!(account_user: member, account: account)
      grant.update!(allowed: JrcContactCenter::ModulePolicy::PERMISSIONS)
      allow(Pabx::Client).to receive(:new).and_raise('Synthetic metadata must never contact the provider')
    end

    def during_stored_read(mutation, &request)
      observed = false
      observer = lambda do |*event|
        sql = event.last.fetch(:sql)
        next if observed || !sql.match?(/\A\s*SELECT/i) || sql.exclude?('"telephony_call_records"')

        observed = true
        mutation.call
      end
      ActiveSupport::Notifications.subscribed(observer, 'sql.active_record', &request)
      observed
    end

    it 'denies recording metadata when its personal grant is revoked during the actual SQL read' do
      observed = during_stored_read(-> { metadata_credential.update!(history_enabled: false) }) do
        get metadata_path, headers: headers
      end
      expect(observed).to be(true)
      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).not_to have_key('has_recording')
      expect(Pabx::Client).not_to have_received(:new)
    end

    it 'denies recording metadata when its view permission is revoked during the actual SQL read' do
      grant = JrcContactCenter::AccessGrant.find_by!(account_user: member, account: account)
      observed = during_stored_read(-> { grant.update!(denied: ['jrc_contact_center_recordings_view']) }) do
        get metadata_path, headers: headers
      end
      expect(observed).to be(true)
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).not_to have_key('has_recording')
      expect(Pabx::Client).not_to have_received(:new)
    end

    it 'preserves authorized metadata from real stored records without requesting provider bytes' do
      get metadata_path, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq('id' => metadata_record.id, 'has_recording' => true, 'recording_state' => 'requestable')
      expect(response.body).not_to include('/var/spool', 'synthetic-password', 'http')
      expect(response.headers['Cache-Control']).to include('no-store', 'private')
      expect(Pabx::Client).not_to have_received(:new)
    end
  end
end
