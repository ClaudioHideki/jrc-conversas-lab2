require 'rails_helper'

RSpec.describe 'Authenticated internal recording links', :pabx, type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:rights) { %w[jrc_contact_center_view jrc_contact_center_recordings_view jrc_contact_center_recordings_share] }
  let(:role) { create(:custom_role, account: account, permissions: rights) }
  let(:headers) { actor.create_new_auth_token }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, code: 'LOCAL', name: 'SYNTHETIC unit', kind: 'sac') }
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'LOCAL', name: 'SYNTHETIC queue') }
  let(:source_call) do
    JrcContactCenter::CallSession.create!(account: account, provider: Pabx::Settings::PROVIDER,
                                          external_session_id: 'synthetic-private-call', correlation_id: 'synthetic-private-origin',
                                          current_unit: unit, current_queue: queue, direction: 'inbound', status: 'ended',
                                          started_at: 60.days.ago, ended_at: 60.days.ago + 1.minute)
  end
  let(:record) do
    TelephonyCallRecord.create!(account: account, provider: Pabx::Settings::PROVIDER, external_tenant: '8', extension: '1410',
                                external_unique_id: source_call.external_session_id, synced_at: Time.current,
                                started_at: source_call.started_at, direction: 'inbound', status: 'answered', has_recording: true,
                                recording_reference: '/var/spool/asterisk/monitor/8/synthetic-private.wav')
  end
  let(:request_id) { '11111111-1111-4111-8111-111111111111' }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/internal_share" }
  let(:body) { { call_session_id: source_call.id.to_s, request_id: request_id } }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    member.update!(role: :agent, custom_role: role)
    create(:telephony_integration, account: account, pabx_settings: pabx_settings(recording_lookup: 'link', sync_enabled: false,
                                                                base_url: "https://pbx-#{account.id}.example.test"),
                                   pabx_username: 'synthetic-user', pabx_password: 'synthetic-password')
    member.update!(created_at: 91.days.ago)
    create(:sip_credential, account: account, user: actor, enabled: true, extension: '1410',
                            call_history_extension: '1410', history_authorized_at: 90.days.ago)
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member)
    JrcContactCenter::CallLeg.create!(account: account, call_session: source_call, account_user: member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: source_call.started_at, ended_at: source_call.ended_at)
    record
    allow(Pabx::Client).to receive(:new) { raise 'No provider I/O is allowed for internal recording links' }
  end

  it 'returns only an audited internal path without media, secrets or access grants' do
    previous = JrcContactCenter::AccessGrant.order(:id).map(&:attributes)
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('private', 'no-store')
    expected = "/app/accounts/#{account.id}/contact-center/gravacoes?recording_id=#{record.id}&call_session_id=#{source_call.id}"
    expect(response.parsed_body).to include('path' => expected, 'recording_id' => record.id.to_s, 'call_session_id' => source_call.id.to_s)
    expect(response.body).not_to match(/recording_reference|synthetic-password|synthetic-user|https?:|token|recipient/)
    audit = Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT).sole
    expect(audit).to have_attributes(user_id: actor.id, auditable_id: record.id, action: 'read', request_uuid: request_id)
    expect(audit.audited_changes).to include('operation' => 'share', 'call_session_id' => source_call.id.to_s)
    expect(JrcContactCenter::AccessGrant.order(:id).map(&:attributes)).to eq(previous)
  end

  it 'does not infer sharing from listening, downloading or administrative capabilities' do
    role.update!(permissions: JrcContactCenter::ModulePolicy::PERMISSIONS - ['jrc_contact_center_recordings_share'])
    member.update!(role: :administrator)
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT)).to be_empty
    expect(response.parsed_body).not_to have_key('path')
  end

  it 'reuses the same audit receipt for an explicitly repeated intent' do
    post endpoint, headers: headers, params: body, as: :json
    first = response.parsed_body
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq(first)
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT).count).to eq(1)
  end

  it 'rejects a changed call identity before producing a link or recording an audit' do
    post endpoint, headers: headers, params: body.merge(call_session_id: (source_call.id + 1).to_s), as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body).to include('error' => 'recording_link_changed')
    expect(response.parsed_body).not_to have_key('path')
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT)).to be_empty
  end

  it 'rejects an idempotency key already attached to a different native target' do
    Audited.audit_class.create!(associated: account, user: actor, auditable: source_call, action: 'read', request_uuid: request_id,
                                comment: JrcContactCenter::RecordingInternalShare::COMMENT,
                                audited_changes: { 'schema_version' => 1, 'operation' => 'share', 'call_session_id' => source_call.id.to_s })
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body).to include('error' => 'recording_share_conflict')
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT).count).to eq(1)
  end

  it 'rechecks both native scope and current rights before reusing an existing link receipt' do
    post endpoint, headers: headers, params: body, as: :json
    role.update!(permissions: rights - ['jrc_contact_center_recordings_share'])
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:unauthorized)
    role.update!(permissions: rights)
    JrcContactCenter::CallLeg.where(call_session: source_call, account_user: member).delete_all
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:not_found)
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT).count).to eq(1)
    expect(response.parsed_body).not_to have_key('path')
  end

  it 'rejects another account and a mismatched PABX extension despite the independent sharing right' do
    foreign = create(:account)
    post "/api/v1/accounts/#{foreign.id}/jrc_contact_center/recordings/#{record.id}/internal_share", headers: headers, params: body, as: :json
    expect(response.status).to be_in([401, 404])
    record.update!(extension: '9999')
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:not_found)
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT)).to be_empty
  end

  it 'rejects malformed IDs, requests and recipient or URL injection without auditing a share' do
    [{ call_session_id: source_call.id }, { call_session_id: "0#{source_call.id}" }, { call_session_id: ['1'] },
     { request_id: 'not-a-request' }, { recipient: actor.id }, { path: 'https://example.test' }].each do |invalid|
      post endpoint, headers: headers, params: body.merge(invalid), as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT)).to be_empty
  end

  it 'returns no link if the audit cannot be persisted' do
    # Rails::Engine merges env_config over request env; scope exception propagation to this example.
    allow(Rails.application).to receive(:env_config).and_return(
      Rails.application.env_config.merge('action_dispatch.show_exceptions' => :none)
    )
    expect(Audited.audit_class).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, 'SYNTHETIC audit failure')
    expect do
      post endpoint, headers: headers, params: body, as: :json
    end.to raise_error(ActiveRecord::StatementInvalid, 'SYNTHETIC audit failure')
    expect(Audited.audit_class.where(comment: JrcContactCenter::RecordingInternalShare::COMMENT)).to be_empty
  end

  it 'allows an authorized viewer to open an old recording by exact identity without sharing, listening or downloading' do
    role.update!(permissions: rights - ['jrc_contact_center_recordings_share'])
    path = "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}"
    get path, headers: headers, params: { call_session_id: source_call.id.to_s }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('id' => record.id.to_s, 'call_session_id' => source_call.id.to_s)
    get "#{path}/playback", headers: headers
    expect(response).to have_http_status(:unauthorized)
    get "#{path}/download", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'rejects a stale deep link before auditing or disclosing metadata and denies a revoked recipient' do
    path = "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}"
    audits = Audited.audit_class.where(comment: 'jrc_contact_center_recording_access_v1')
    before_ids = audits.order(:id).ids
    expect(audits.where(auditable: record)).to be_empty
    get path, headers: headers, params: { call_session_id: (source_call.id + 1).to_s }
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body).not_to have_key('item')
    expect(audits.order(:id).ids).to eq(before_ids)
    expect(audits.where(auditable: record)).to be_empty
    role.update!(permissions: rights - ['jrc_contact_center_recordings_view'])
    get path, headers: headers, params: { call_session_id: source_call.id.to_s }
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('item')
  end

  it 'exposes the operation through the existing scoped recording audit reader' do
    role.update!(permissions: rights + ['jrc_contact_center_audit'])
    post endpoint, headers: headers, params: body, as: :json
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/access_history", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').sole).to include('operation' => 'share', 'request_id' => request_id)
  end
end
