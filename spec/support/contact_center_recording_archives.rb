# frozen_string_literal: true

# Native scoped account, personal SIP history and recorded call reused by request and committed concurrency cases.
RSpec.shared_context 'with native authorized recording archive source' do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:role) do
    rights = %w[jrc_contact_center_view jrc_contact_center_recordings_view jrc_contact_center_recordings_download]
    create(:custom_role, account: account, permissions: rights)
  end
  let(:company) { account.master_companies.create!(name: 'SYNTHETIC recording issuer', relationship_type: 'internal') }
  let(:business) { account.jrc_crm_business_units.create!(operating_company: company, code: 'A', name: 'SYNTHETIC recording business unit') }
  let(:unit) do
    JrcContactCenter::Unit.create!(account: account, code: 'A', name: 'SYNTHETIC recording unit', kind: 'sac',
                                   settings: { issuer_company_id: company.id, business_unit_id: business.id })
  end
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'A', name: 'SYNTHETIC recording queue') }
  let(:integration) do
    create(:telephony_integration, account: account, pabx_settings: pabx_settings(recording_lookup: 'link', sync_enabled: false,
                                                                base_url: "https://pbx-#{account.id}.example.test"),
                                   pabx_username: 'synthetic-user', pabx_password: 'synthetic-password')
  end
  let(:source_call) do
    JrcContactCenter::CallSession.create!(account: account, provider: Pabx::Settings::PROVIDER,
                                          external_session_id: 'synthetic-recorded-call', correlation_id: 'synthetic-recording-origin',
                                          current_unit: unit, current_queue: queue, direction: 'inbound', status: 'ended',
                                          started_at: 30.minutes.ago, ended_at: 29.minutes.ago)
  end
  let(:record) do
    TelephonyCallRecord.create!(account: account, provider: Pabx::Settings::PROVIDER, external_tenant: '8', extension: '1410',
                                external_unique_id: source_call.external_session_id, synced_at: Time.current,
                                started_at: source_call.started_at, direction: 'inbound', status: 'answered',
                                caller: '551100000001', callee: '1410', has_recording: true,
                                recording_reference: '/var/spool/asterisk/monitor/8/synthetic-test.wav')
  end

  let(:second_source) do
    call = source_call.dup
    call.assign_attributes(external_session_id: 'synthetic-second-archive-call', correlation_id: 'synthetic-second-archive-origin')
    call.save!
    JrcContactCenter::CallLeg.create!(account: account, call_session: call, account_user: member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: call.started_at, ended_at: call.ended_at)
    row = record.dup
    row.assign_attributes(external_unique_id: call.external_session_id, recording_reference: '/var/spool/asterisk/monitor/8/synthetic-second.wav')
    row.save!
    [row, call]
  end

  def two_items
    row, call = second_source
    selection + [{ 'recording_id' => row.id.to_s, 'call_session_id' => call.id.to_s }]
  end

  def audio
    "RIFF#{[36].pack('V')}WAVEfmt #{[16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv')}data#{[0].pack('V')}".b
  end

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    member.update!(role: :agent, custom_role: role)
    integration
    member.update!(created_at: 91.days.ago)
    create(:sip_credential, account: account, user: actor, enabled: true, extension: '1410',
                            call_history_extension: '1410', history_authorized_at: 90.days.ago)
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: company, business_unit: business,
                                                active: true, structure_managed: true)
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member)
    JrcContactCenter::CallLeg.create!(account: account, call_session: source_call, account_user: member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: source_call.started_at, ended_at: source_call.ended_at)
    record
    allow(Pabx::Client).to receive(:new) { raise 'External PABX client forbidden in native recording tests' }
  end
end
