# frozen_string_literal: true

require 'rails_helper'
require 'csv'

# Real authenticated HTTP/PostgreSQL scopes. Only the existing provider byte boundary is substituted.
RSpec.describe 'Control Desk recordings through both native scoped domains', :pabx, type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:rights) { %w[jrc_contact_center_view jrc_contact_center_recordings_view jrc_contact_center_recordings_listen] }
  let(:role) { create(:custom_role, account: account, permissions: rights) }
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
  let(:audio) { "RIFF#{[36].pack('V')}WAVEfmt #{[16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv')}data#{[0].pack('V')}".b }

  def path
    "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings"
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

  it 'lists only an exact native provider and call identity with real scoped totals and private metadata' do
    account.update!(reporting_timezone: 'Brasilia')
    original_zone = Time.zone.tzinfo.identifier
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body.fetch('items').sole).to include('id' => record.id.to_s, 'call_session_id' => source_call.id.to_s,
                                                'unit_id' => unit.id.to_s, 'queue_id' => queue.id.to_s)
    expect(body.fetch('meta')).to include('page' => 1, 'per_page' => 20, 'total' => 1)
    expect(body.fetch('period')).to include('timezone' => 'Brasilia', 'timezone_identifier' => 'America/Sao_Paulo')
    expect(Time.zone.tzinfo.identifier).to eq(original_zone)
    expect(response.headers['Cache-Control']).to include('private', 'no-store')
    expect(response.body).not_to match(/recording_reference|synthetic-password|synthetic-user|service_url|metadata/)
  end

  it 'combines canonical result and direction filters before real scoped totals and pagination' do
    get path, headers: headers, params: { status: 'answered', direction: 'inbound' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    expect(response.parsed_body.values_at('meta', 'summary').map { |value| value.fetch('total') }).to eq([1, 1])
    get path, headers: headers, params: { status: 'answered', direction: 'outbound' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    expect(response.parsed_body.dig('meta', 'total')).to eq(0)
    expect(response.parsed_body.dig('summary', 'total')).to eq(0)
  end

  it 'keeps an explicit native unknown result distinct from an unfiltered request' do
    get path, headers: headers, params: { status: 'unknown' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    record.update!(status: 'unknown')
    get path, headers: headers, params: { status: 'unknown', direction: 'inbound' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
  end

  [
    { status: %w[answered unanswered] }, { direction: %w[inbound outbound] },
    { status: { value: 'answered' } }, { direction: { value: 'inbound' } },
    { status: 'not_a_native_status' }, { direction: 'not_a_native_direction' }
  ].each do |criteria|
    it "rejects malformed native recording criteria #{criteria.inspect} without returning a broader successful list" do
      get path, headers: headers, params: criteria
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.fetch('error')).to eq('invalid_recording_filter')
      expect(response.parsed_body).not_to have_key('items')
      expect(response.body).not_to include(record.external_unique_id)
    end
  end

  it 'keeps an uncorrelated native recording unavailable without guessing from phone numbers' do
    source_call.update!(external_session_id: 'synthetic-other-identity')
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    get "#{path}/#{record.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'does not equate the proposed jrc_pabx adapter and the existing native recording provider' do
    source_call.update!(provider: 'jrc_pabx')
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
  end

  it 'retains own-extension authorization despite an exact permitted call identity' do
    record.update!(extension: '9999')
    get "#{path}/#{record.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'does not expose a same-queue call in which the ordinary viewer did not participate' do
    other = create(:user, account: account)
    source_call.legs.each { |leg| leg.update!(account_user_id: account.account_users.find_by!(user: other).id) }
    get "#{path}/#{record.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'rejects a direct record in another native operational unit despite an existing personal leg' do
    other_business = account.jrc_crm_business_units.create!(operating_company: company, code: 'B', name: 'SYNTHETIC denied business unit')
    other_unit = JrcContactCenter::Unit.create!(account: account, code: 'B', name: 'SYNTHETIC denied recording unit', kind: 'sac',
                                                settings: { issuer_company_id: company.id, business_unit_id: other_business.id })
    source_call.update!(current_unit: other_unit)
    get "#{path}/#{record.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(other_unit.name, record.external_unique_id)
  end

  it 'never borrows another account session or accepts caller account and user parameters as authority' do
    foreign = create(:user, account: create(:account))
    get "#{path}/#{record.id}", headers: foreign.create_new_auth_token, params: { account_id: account.id, user_id: actor.id }
    expect(response).to have_http_status(:unauthorized)
  end

  it 'rejects revoked view authority even when the URL and personal SIP extension are still known' do
    role.update!(permissions: ['jrc_contact_center_view'])
    get "#{path}/#{record.id}", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'filters and pages before calculating scoped totals and restores the unfiltered authorized list' do
    get path, headers: headers, params: { q: 'synthetic-missing', unit_id: unit.id, queue_id: queue.id }
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
    get path, headers: headers, params: { page: 2, per_page: 1 }
    expect(response.parsed_body.fetch('items')).to be_empty
    expect(response.parsed_body.fetch('meta')).to include('page' => 2, 'total' => 1)
    get path, headers: headers
    expect(response.parsed_body.fetch('items').sole.fetch('id')).to eq(record.id.to_s)
  end

  it 'rejects an invalid period and unknown unit filters without silently widening the search' do
    get path, headers: headers, params: { from: '2026-02-30', to: '2026-03-01' }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('invalid_recording_range')
    get path, headers: headers, params: { unit_id: 9_223_372_036_854_775_806 }
    expect(response).to have_http_status(:not_found)
  end

  it 'separates actual listening from download authority and records only safe native audit identifiers' do
    provider = instance_double(Pabx::Provider, recording: { body: audio, content_type: 'audio/wav' })
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    get "#{path}/#{record.id}/playback", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.body.b).to eq(audio)
    expect(response.headers['Content-Disposition']).to include('inline')
    expect(response.headers['X-Jrc-Recording-Content-Sha256']).to eq(Digest::SHA256.hexdigest(audio))
    audit = Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1').sole
    expect(audit.audited_changes).to include('operation' => 'listen', 'call_session_id' => source_call.id.to_s)
    expect(audit.audited_changes.to_json).not_to include('/var/spool', '551100000001', 'synthetic-password')
    get "#{path}/#{record.id}/download", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'downloads only with the independent native permission and preserves an audited exact byte identity' do
    role.update!(permissions: rights + ['jrc_contact_center_recordings_download'])
    provider = instance_double(Pabx::Provider, recording: { body: audio, content_type: 'audio/wav' })
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    get "#{path}/#{record.id}/download", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.body.b).to eq(audio)
    expect(response.headers['Content-Disposition']).to include('attachment')
    expect(response.headers['X-Jrc-Recording-Content-Sha256']).to eq(Digest::SHA256.hexdigest(audio))
    expect(response.headers).to include('X-Jrc-Recording-Account' => account.id.to_s, 'X-Jrc-Recording-Call' => source_call.id.to_s)
    audit = Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1').sole
    expect(audit.audited_changes.fetch('operation')).to eq('download')
  end

  it 'normalizes a natively permitted octet-stream WAV without exposing a generic or provider-controlled filename' do
    role.update!(permissions: rights + ['jrc_contact_center_recordings_download'])
    provider = instance_double(Pabx::Provider, recording: { body: audio, content_type: 'application/octet-stream' })
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    get "#{path}/#{record.id}/download", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('audio/wav')
    expect(response.body.b).to eq(audio)
    expect(response.headers['Content-Disposition']).to include("filename=\"call-#{record.id}.wav\"")
    expect(response.headers['Content-Disposition']).not_to include('/var/spool', 'synthetic-test')
  end

  it 'refuses unknown generic binary data without recording successful media access' do
    provider = instance_double(Pabx::Provider, recording: { body: 'SYNTHETIC invalid binary', content_type: 'application/octet-stream' })
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    get "#{path}/#{record.id}/playback", headers: headers
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('INVALID_RECORDING')
    expect(response.body).not_to include('SYNTHETIC invalid binary')
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
  end

  it 'rechecks a revoked permission after native provider I/O without disclosing bytes or recording successful access' do
    provider = instance_double(Pabx::Provider)
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    allow(provider).to receive(:recording) do
      role.update!(permissions: ['jrc_contact_center_view'])
      { body: audio, content_type: 'audio/wav' }
    end
    get "#{path}/#{record.id}/playback", headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.body.b).not_to eq(audio)
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
  end

  it 'does not disclose bytes after the native provider connection or credentials change during I/O' do
    provider = instance_double(Pabx::Provider)
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    allow(provider).to receive(:recording) do
      integration.update!(pabx_password: 'synthetic-replaced-password')
      { body: audio, content_type: 'audio/wav' }
    end
    get "#{path}/#{record.id}/playback", headers: headers
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('recording_source_changed')
    expect(response.body.b).not_to eq(audio)
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
  end

  it 'rechecks native corporate coverage after provider I/O rather than relying on an old authorized metadata read' do
    provider = instance_double(Pabx::Provider)
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    allow(provider).to receive(:recording) do
      account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
      { body: audio, content_type: 'audio/wav' }
    end
    get "#{path}/#{record.id}/playback", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(response.body.b).not_to eq(audio)
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
  end

  it 'does not disclose bytes from a recording reference that changed during provider I/O' do
    provider = instance_double(Pabx::Provider)
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    allow(provider).to receive(:recording) do
      record.update!(recording_reference: 'SYNTHETIC replaced private reference')
      { body: audio, content_type: 'audio/wav' }
    end
    get "#{path}/#{record.id}/playback", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(response.body.b).not_to eq(audio)
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
  end

  def playable_source_revision
    provider = instance_double(Pabx::Provider)
    expect(provider).to receive(:recording).once.and_return(body: audio, content_type: 'audio/wav')
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
    get "#{path}/#{record.id}/playback", headers: headers
    response.headers.fetch('X-Jrc-Recording-Revision')
  end

  it 'records each native reproduction with current authority and reuses one receipt for an explicit retry key' do
    revision = playable_source_revision
    input = { source_revision: revision, request_id: SecureRandom.uuid }
    post "#{path}/#{record.id}/reproduce", headers: headers, params: input
    expect(response).to have_http_status(:ok)
    first = response.parsed_body
    post "#{path}/#{record.id}/reproduce", headers: headers, params: input
    expect(response.parsed_body).to eq(first)
    audits = Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_reproduction_v1')
    expect(audits.count).to eq(1)
    audit = audits.sole
    expect(audit.user).to eq(actor)
    expect(audit.audited_changes).to include('operation' => 'reproduce', 'call_session_id' => source_call.id.to_s)
    expect(audit.audited_changes.to_json).not_to include('/var/spool', '551100000001', 'synthetic-password')
  end

  it 'refuses a malformed reproduction key without creating a successful audit' do
    input = { source_revision: playable_source_revision, request_id: 'SYNTHETIC invalid audit key' }
    post "#{path}/#{record.id}/reproduce", headers: headers, params: input
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('invalid_recording_request')
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_reproduction_v1')).to be_empty
  end

  it 'refuses to log an old media source after its recording reference changed' do
    input = { source_revision: playable_source_revision, request_id: SecureRandom.uuid }
    record.update!(recording_reference: 'SYNTHETIC changed recording source')
    post "#{path}/#{record.id}/reproduce", headers: headers, params: input
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('recording_source_changed')
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_reproduction_v1')).to be_empty
  end

  it 'rechecks current listening authority for every reproduction instead of treating prior bytes as a grant' do
    input = { source_revision: playable_source_revision, request_id: SecureRandom.uuid }
    role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
    post "#{path}/#{record.id}/reproduce", headers: headers, params: input
    expect(response).to have_http_status(:unauthorized)
    expect(Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_reproduction_v1')).to be_empty
  end

  context 'with explicit recording audit authority' do
    let(:rights) { super() + ['jrc_contact_center_audit'] }

    it 'pages actual native read events and emits only bounded authorized identifiers in the account timezone' do
      account.update!(reporting_timezone: 'America/Sao_Paulo')
      2.times { get "#{path}/#{record.id}", headers: headers }
      audits = Audited.audit_class.where(auditable: record, comment: JrcContactCenter::RecordingAudit::COMMENTS)
      expect([audits.count, audits.last.audited_changes.dig('cc_scope', 'after', 'business_unit_id')]).to eq([2, business.id.to_s])
      get "#{path}/#{record.id}/access_history", headers: headers, params: { per_page: 1 }
      expect(response).to have_http_status(:ok)
      first = response.parsed_body
      expect(first).to include('account_id' => account.id.to_s, 'recording_id' => record.id.to_s, 'timezone' => 'America/Sao_Paulo',
                               'meta' => include('page' => 1, 'total' => 2, 'pages' => 2, 'per_page' => 1))
      item = first.fetch('items').sole
      expect([item.keys.sort, item.slice('actor_id', 'operation')])
        .to eq([%w[id created_at actor_id operation request_id].sort, { 'actor_id' => actor.id.to_s, 'operation' => 'view' }])
      expect(response.body).not_to include(actor.email, record.caller, 'recording_reference', '/var/spool', 'audited_changes')
      get "#{path}/#{record.id}/access_history", headers: headers, params: { page: 2, per_page: 1 }
      expect(response.parsed_body.fetch('items').sole.fetch('id')).not_to eq(first.fetch('items').sole.fetch('id'))
      expect(response.headers['Cache-Control']).to include('private', 'no-store')
    end

    it 'keeps the historical access events stored but hides legacy unknown and unauthorized historical unit snapshots' do
      get "#{path}/#{record.id}", headers: headers
      current = Audited.audit_class.where(auditable: record, comment: 'jrc_contact_center_recording_access_v1').sole
      legacy = Audited.audit_class.create!(auditable: record, associated: account, user: actor, action: 'read',
                                           comment: current.comment, audited_changes: { 'operation' => 'view', 'schema_version' => 1 })
      fields = current.audited_changes.deep_dup
      fields['cc_scope'].each_value { |scope| scope['unit_id'] = '9223372036854775806' }
      outside = Audited.audit_class.create!(auditable: record, associated: account, user: actor, action: 'read',
                                            comment: current.comment, audited_changes: fields)
      get "#{path}/#{record.id}/access_history", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([current.id.to_s])
      expect(Audited.audit_class.where(id: [legacy.id, outside.id]).count).to eq(2)
    end

    it 'does not expose recording events through the ordinary account audit relation after audit authority is withdrawn' do
      get "#{path}/#{record.id}", headers: headers
      audit = Audited.audit_class.where(auditable: record, comment: JrcContactCenter::RecordingAudit::COMMENTS).sole
      relation = Audited.audit_class.where(associated: account)
      context = { account: account, account_user: member.reload, user: actor }
      expect(JrcContactCenter::ConfigurationAuditScope.protect_native_list(relation, context).pluck(:id)).to include(audit.id)
      role.update!(permissions: rights - ['jrc_contact_center_audit'])
      get "#{path}/#{record.id}/access_history", headers: headers
      expect(response).to have_http_status(:unauthorized)
      member.reload
      expect(JrcContactCenter::ConfigurationAuditScope.protect_native_list(relation, context).pluck(:id)).not_to include(audit.id)
    end

    it 'does not expose the recording history from another account or after the native corporate coverage is withdrawn' do
      get "#{path}/#{record.id}", headers: headers
      foreign = create(:user, account: create(:account))
      get "#{path}/#{record.id}/access_history", headers: foreign.create_new_auth_token
      expect(response).to have_http_status(:unauthorized)
      account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
      get "#{path}/#{record.id}/access_history", headers: headers
      expect(response).to have_http_status(:not_found)
      context = { account: account, account_user: member.reload, user: actor }
      expect(JrcContactCenter::RecordingAudit.new(context: context).call).to be_empty
    end

    it 'honors the native audit feature without converting unavailable history into an empty successful response' do
      account.disable_features!('audit_logs')
      get "#{path}/#{record.id}/access_history", headers: headers
      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body.fetch('error')).to eq('native_audit_unavailable')
      expect(response.parsed_body).not_to have_key('items')
    end

    it 'hides recording events from the generic audit relation when native personal history is disabled without hiding ordinary events' do
      get "#{path}/#{record.id}", headers: headers
      recording_audit = Audited.audit_class.where(auditable: record, comment: JrcContactCenter::RecordingAudit::COMMENTS).sole
      ordinary = Audited.audit_class.create!(auditable: account, associated: account, user: actor, action: 'read',
                                             comment: 'synthetic ordinary audit', audited_changes: { 'operation' => 'view' })
      account.sip_credentials.find_by!(user: actor).update!(enabled: false, history_enabled: false)
      context = { account: account, account_user: member.reload, user: actor }
      scope = JrcContactCenter::ConfigurationAuditScope.protect_native_list(Audited.audit_class.where(associated: account), context)
      expect(scope.pluck(:id)).to include(ordinary.id)
      expect(scope.pluck(:id)).not_to include(recording_audit.id)
    end

    it 'keeps the native Enterprise account audit HTTP endpoint from bypassing independent recording audit authority' do
      member.update!(role: :administrator)
      get "#{path}/#{record.id}", headers: headers
      audit = Audited.audit_class.where(auditable: record, comment: JrcContactCenter::RecordingAudit::COMMENTS).sole
      role.update!(permissions: rights - ['jrc_contact_center_audit'])
      get "/api/v1/accounts/#{account.id}/audit_logs", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('audit_logs').pluck('id')).not_to include(audit.id)
      expect(response.body).not_to include(record.external_unique_id, record.recording_reference)
    end

    it 'intersects native Enterprise account audit HTTP history with the current recording and historical operational unit' do
      member.update!(role: :administrator)
      get "#{path}/#{record.id}", headers: headers
      audit = Audited.audit_class.where(auditable: record, comment: JrcContactCenter::RecordingAudit::COMMENTS).sole
      fields = audit.audited_changes.deep_dup
      fields['cc_scope'].each_value { |scope| scope['unit_id'] = '9223372036854775806' }
      outside = Audited.audit_class.create!(auditable: record, associated: account, user: actor, action: 'read',
                                            comment: audit.comment, audited_changes: fields)
      get "/api/v1/accounts/#{account.id}/audit_logs", headers: headers
      expect(response).to have_http_status(:ok)
      rows = response.parsed_body.fetch('audit_logs')
      expect(rows.pluck('id')).to include(audit.id)
      expect(rows.pluck('id')).not_to include(outside.id)
      expect(rows.find { |row| row['id'] == audit.id }.fetch('audited_changes')).to eq(audit.audited_changes)
    end
  end

  it 'aggregates measured duration across all authorized rows before pagination' do
    record.update!(duration_seconds: 125)
    second_call = source_call.dup
    second_call.external_session_id = 'SYNTHETIC-second-recording-total'
    second_call.correlation_id = 'SYNTHETIC-second-recording-total'
    second_call.save!
    second_leg = source_call.legs.first.dup
    second_leg.call_session = second_call
    second_leg.save!
    second = record.dup
    second.external_unique_id = second_call.external_session_id
    second.duration_seconds = 0
    second.save!
    get path, headers: headers, params: { page: 2, per_page: 1 }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').length).to eq(1)
    expect(response.parsed_body.fetch('summary')).to eq(
      'total' => 2, 'duration_measured_count' => 2, 'duration_missing_count' => 0, 'duration_seconds' => 125, 'duration_unit' => 'seconds'
    )
  end

  it 'keeps a missing duration unknown while preserving the real authorized recording count' do
    record.update!(duration_seconds: nil)
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('summary')).to eq(
      'total' => 1, 'duration_measured_count' => 0, 'duration_missing_count' => 1, 'duration_seconds' => nil, 'duration_unit' => 'seconds'
    )
  end

  it 'treats invalid negative provider durations as missing rather than subtracting from the total' do
    record.update!(duration_seconds: -1)
    get path, headers: headers
    expect(response.parsed_body.fetch('summary')).to include(
      'duration_measured_count' => 0, 'duration_missing_count' => 1, 'duration_seconds' => nil
    )
  end

  it 'uses the same filtered universe for duration and rows and never adds a personally unauthorized call' do
    record.update!(duration_seconds: 125)
    get path, headers: headers, params: { q: 'SYNTHETIC-no-match' }
    expect(response.parsed_body.fetch('summary')).to include('total' => 0, 'duration_seconds' => nil)
    expect(response.parsed_body.fetch('items')).to be_empty
    source_call.legs.first.update!(account_user_id: nil)
    get path, headers: headers
    expect(response.parsed_body.fetch('summary')).to include('total' => 0, 'duration_seconds' => nil)
    expect(response.parsed_body.fetch('items')).to be_empty
  end

  context 'with an explicitly linked native customer filter' do
    before do
      account.enable_features!('jrc_customer_master')
      role.update!(permissions: rights + ['contact_manage'])
      contact = create(:contact, account: account, master_company: company, name: 'SYNTHETIC recording customer')
      source_call.update!(contact: contact, company: company)
    end

    it 'filters exact native links before pagination and duration totals without exposing customer data' do
      contact = source_call.contact
      other_contact = create(:contact, account: account, master_company: company)
      other_call = source_call.dup
      other_call.update!(contact: other_contact, external_session_id: 'SYNTHETIC-other-customer', correlation_id: 'SYNTHETIC-other-customer')
      other_leg = source_call.legs.sole.dup
      other_leg.update!(call_session: other_call)
      other_record = record.dup
      other_record.update!(external_unique_id: other_call.external_session_id, duration_seconds: 900)
      record.update!(duration_seconds: 125)
      get path, headers: headers, params: { contact_id: contact.id.to_s, per_page: 1 }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
      expect(response.parsed_body.fetch('summary')).to include('total' => 1, 'duration_seconds' => 125)
      expect(response.body).not_to include(contact.name, other_record.external_unique_id)
      get path, headers: headers, params: { contact_id: contact.id.to_s, per_page: 1, page: 2 }
      expect(response.parsed_body.fetch('items')).to be_empty
      expect(response.parsed_body.fetch('meta')).to include('total' => 1, 'pages' => 1)
    end

    it 'does not infer a customer link from matching telephone numbers or rewrite the native call' do
      contact = source_call.contact
      contact.update!(phone_number: "+#{record.caller}")
      source_call.update!(contact: nil, company: nil)
      get path, headers: headers, params: { contact_id: contact.id.to_s }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to be_empty
      expect(response.parsed_body.fetch('summary')).to include('total' => 0, 'duration_seconds' => nil)
      expect(source_call.reload.contact_id).to be_nil
      get path, headers: headers
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    end

    it 'preserves personal recording visibility even when the linked customer is accessible in the directory' do
      contact = source_call.contact
      source_call.legs.sole.update!(account_user_id: nil)
      get path, headers: headers, params: { contact_id: contact.id.to_s }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to be_empty
      expect(response.parsed_body.dig('meta', 'total')).to eq(0)
    end

    it 'rejects a foreign-account contact and an uncovered same-account customer before listing recordings' do
      foreign = create(:contact, account: create(:account))
      hidden_company = account.master_companies.create!(name: 'SYNTHETIC inaccessible customer company', relationship_type: 'internal')
      hidden = create(:contact, account: account, master_company: hidden_company)
      [foreign, hidden].each do |customer|
        get path, headers: headers, params: { contact_id: customer.id.to_s }
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(record.external_unique_id, customer.name)
        expect(response.parsed_body).not_to have_key('summary')
      end
    end

    it 'requires current directory authority only when a customer filter is explicitly supplied' do
      contact = source_call.contact
      role.update!(permissions: rights)
      get path, headers: headers, params: { contact_id: contact.id.to_s }
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).not_to have_key('items')
      get path, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    end

    ['0', '-1', '1x', '9223372036854775808', %w[1 2], { id: '1' }].each do |value|
      it "rejects malformed customer filter #{value.inspect} without a broader successful query" do
        get path, headers: headers, params: { contact_id: value }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.fetch('error')).to eq('invalid_recording_filter')
        expect(response.parsed_body).not_to have_key('items')
        get path, headers: headers, params: { customer_company_id: value }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.fetch('error')).to eq('invalid_recording_filter')
        expect(response.parsed_body).not_to have_key('items')
      end
    end
  end

  context 'with the approved current Cadastro Mestre client company filter' do
    before do
      account.enable_features!('jrc_customer_master')
      role.update!(permissions: rights + ['contact_manage'])
      client_company = account.master_companies.create!(name: 'SYNTHETIC client company', relationship_type: 'customer')
      contact = create(:contact, account: account, master_company: client_company)
      source_call.update!(contact: contact, company: company)
    end

    it 'uses the client company rather than the issuer and preserves call history' do
      client_company = source_call.contact.master_company
      get path, headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
      get path, headers: headers, params: { customer_company_id: company.id.to_s }
      expect(response.parsed_body.fetch('items')).to be_empty
      expect(source_call.reload.company_id).to eq(company.id)
    end

    it 'uses the same explicit client company in listing quality denominator and CSV metadata export' do
      client_company = source_call.contact.master_company
      other_call = source_call.dup
      other_call.update!(contact: create(:contact, account: account, master_company: company),
                         external_session_id: 'synthetic-other-company', correlation_id: 'synthetic-other-company-origin')
      source_call.legs.sole.dup.update!(call_session: other_call)
      record.dup.update!(external_unique_id: other_call.external_session_id)
      get path, headers: headers
      expect(response.parsed_body.fetch('meta').fetch('total')).to eq(2)
      allow(JrcVoiceQuality::AnalysisMetricReader).to receive(:new).and_return(
        instance_double(JrcVoiceQuality::AnalysisMetricReader, call: {})
      )
      role.update!(permissions: role.permissions + ['jrc_contact_center_reports'])
      get path, headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
      get "#{path}/quality_report", headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response.parsed_body.fetch('quality_summary')).to include('universe' => 1, 'analyzed' => 0)
      get "/api/v1/accounts/#{account.id}/jrc_contact_center/reports/recordings/export", headers: headers,
                                                                                         params: { customer_company_id: client_company.id.to_s }
      expect(response).to have_http_status(:ok)
      expect(CSV.parse(response.body).drop(1).map(&:first)).to eq([record.id.to_s])
      expect(response.headers.fetch('X-Content-SHA256')).to eq(Digest::SHA256.hexdigest(response.body))
    end

    it 'uses the current native client membership without rewriting the call snapshot' do
      client_company = source_call.contact.master_company
      source_call.contact.update!(master_company: company)
      get path, headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response.parsed_body.fetch('items')).to be_empty
      get path, headers: headers, params: { customer_company_id: company.id.to_s }
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
      expect(source_call.reload.company_id).to eq(company.id)
    end

    it 'does not infer company membership from an issuer snapshot or a matching phone number' do
      client_company = source_call.contact.master_company
      source_call.contact.update!(phone_number: "+#{record.caller}")
      source_call.update!(contact: nil, company: client_company)
      get path, headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('meta', 'total')).to eq(0)
      expect(source_call.reload.contact_id).to be_nil
    end

    it 'preserves personal call visibility when the client company is visible' do
      client_company = source_call.contact.master_company
      source_call.legs.sole.update!(account_user_id: nil)
      get path, headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to be_empty
    end

    it 'rejects foreign and uncovered native companies without returning recording metadata' do
      foreign = create(:account).master_companies.create!(name: 'SYNTHETIC foreign', relationship_type: 'customer')
      hidden = account.master_companies.create!(name: 'SYNTHETIC uncovered issuer', relationship_type: 'internal')
      [foreign, hidden].each do |target|
        get path, headers: headers, params: { customer_company_id: target.id.to_s }
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include(record.external_unique_id, target.name)
      end
    end

    it 'requires native directory access only for an explicitly requested client-company filter' do
      client_company = source_call.contact.master_company
      role.update!(permissions: rights)
      get path, headers: headers, params: { customer_company_id: client_company.id.to_s }
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).not_to have_key('items')
      get path, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    end
  end

  it 'keeps native recording rows and period totals independent of an unavailable optional NICO processor' do
    allow(JrcContactCenter::NicoRecordingProcessor).to receive(:new).and_raise('SYNTHETIC optional AI unavailable')
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/context", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('counts')).to include('units' => 1, 'queues' => 1, 'active_calls' => 0)
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    expect(response.parsed_body.values_at('meta', 'summary').map { |value| value.fetch('total') }).to eq([1, 1])
    expect(JrcContactCenter::NicoRecordingProcessor).not_to have_received(:new)
  end
end
