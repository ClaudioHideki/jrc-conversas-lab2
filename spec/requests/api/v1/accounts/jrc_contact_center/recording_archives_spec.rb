# frozen_string_literal: true

require 'rails_helper'
require 'zip'
require 'stringio'
require 'digest'

# Real authenticated HTTP/PostgreSQL scopes. External media and the explicitly labelled audit fault are substituted.
RSpec.describe 'Control Desk selected recording archives through both native scoped domains', :pabx, type: :request do
  include_context 'with native authorized recording archive source'

  let(:provider) { instance_double(Pabx::Provider, recording: { body: audio, content_type: 'audio/wav' }) }
  let(:selection) { [{ 'recording_id' => record.id.to_s, 'call_session_id' => source_call.id.to_s }] }

  before do
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(provider)
  end

  def archive_path
    "/api/v1/accounts/#{account.id}/jrc_contact_center/recording_archives"
  end

  def submit(items = selection, extra = {})
    post archive_path, headers: actor.create_new_auth_token, params: { items: items }.merge(extra), as: :json
  end

  def downloads
    Audited.audit_class.where(associated: account, comment: 'jrc_contact_center_recording_access_v1')
           .select { |row| row.audited_changes['operation'] == 'download' }
  end

  it 'binds the complete private response to the account, exact selection and actual ZIP digest' do
    items = two_items
    submit(items)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('application/zip')
    expect(response.headers['Cache-Control']).to include('private', 'no-store')
    expect(response.headers['X-Jrc-Recording-Archive-Account']).to eq(account.id.to_s)
    expect(response.headers['X-Jrc-Recording-Archive-Count']).to eq('2')
    expect(response.headers['X-Jrc-Recording-Archive-Sha256']).to eq(Digest::SHA256.hexdigest(response.body.b))
    expected = Digest::SHA256.hexdigest(JSON.generate(items.map { |row| row.sort.to_h }))
    expect(response.headers['X-Jrc-Recording-Archive-Selection']).to eq(expected)
  end

  it 'contains the two exact authorized private audio files with a sanitized independently verifiable manifest' do
    submit(two_items)
    Zip::File.open_buffer(StringIO.new(response.body.b)) do |archive|
      manifest = JSON.parse(archive.read('manifesto.json'))
      expect(manifest.fetch('account_id')).to eq(account.id.to_s)
      names = ["call-#{record.id}.wav", "call-#{second_source.first.id}.wav", 'manifesto.json']
      expect(archive.entries.map(&:name).sort).to eq(names.sort)
      manifest.fetch('items').each do |entry|
        expect(archive.read(entry.fetch('archive_name')).b).to eq(audio)
        expect(entry.fetch('sha256')).to eq(Digest::SHA256.hexdigest(audio))
      end
      expect(manifest.to_json).not_to match(%r{recording_reference|/var/spool|synthetic-password|551100000001})
    end
  end

  it 'commits independent native access receipts and preserves every original recording attribute' do
    items = two_items
    originals = [record, second_source.first].map(&:attributes)
    submit(items)
    expect(response).to have_http_status(:ok)
    expect(downloads.map(&:auditable_id).sort).to eq([record.id, second_source.first.id].sort)
    expect(downloads.map(&:user_id).uniq).to eq([actor.id])
    expect([record, second_source.first].map { |row| row.reload.attributes }).to eq(originals)
  end

  it 'does not infer download permission from listening or administrator-like client parameters' do
    role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view jrc_contact_center_recordings_listen])
    expect(provider).not_to receive(:recording)
    submit
    expect(response).to have_http_status(:unauthorized)
    expect(downloads).to be_empty
  end

  it 'requires a real authenticated session before reading any selected media' do
    expect(provider).not_to receive(:recording)
    post archive_path, params: { items: selection }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(downloads).to be_empty
  end

  it 'rejects foreign actors and mixed-account selections before any media read' do
    foreign = create(:user, account: create(:account))
    expect(provider).not_to receive(:recording)
    post archive_path, headers: foreign.create_new_auth_token, params: { items: selection }, as: :json
    expect(response).to have_http_status(:unauthorized)
    other = foreign.accounts.first
    foreign_call = JrcContactCenter::CallSession.create!(account: other, provider: Pabx::Settings::PROVIDER,
                                                         external_session_id: 'synthetic-foreign-archive-call',
                                                         correlation_id: 'synthetic-foreign-archive-origin', direction: 'inbound',
                                                         status: 'ended', started_at: 30.minutes.ago, ended_at: 29.minutes.ago)
    foreign_record = record.dup
    foreign_record.assign_attributes(account: other, external_unique_id: foreign_call.external_session_id)
    foreign_record.save!
    submit(selection + [{ 'recording_id' => foreign_record.id.to_s, 'call_session_id' => foreign_call.id.to_s }])
    expect(response).to have_http_status(:not_found)
    expect(downloads).to be_empty
  end

  it 'rejects the whole mixed selection before I/O if one current call is outside native corporate coverage' do
    items = two_items
    other_business = account.jrc_crm_business_units.create!(operating_company: company, code: 'B', name: 'SYNTHETIC denied archive business')
    other_unit = JrcContactCenter::Unit.create!(account: account, code: 'B', name: 'SYNTHETIC denied archive unit', kind: 'sac',
                                                settings: { issuer_company_id: company.id, business_unit_id: other_business.id })
    other_queue = JrcContactCenter::Queue.create!(account: account, unit: other_unit, code: 'B', name: 'SYNTHETIC denied archive queue')
    second_source.last.update!(current_unit: other_unit, current_queue: other_queue)
    expect(provider).not_to receive(:recording)
    submit(items)
    expect(response).to have_http_status(:not_found)
    expect(downloads).to be_empty
  end

  it 'rejects a stale recording and call pairing without guessing an identity from the selected ID' do
    expect(provider).not_to receive(:recording)
    submit([selection.first.merge('call_session_id' => '9223372036854775807')])
    expect(response).to have_http_status(:conflict)
    expect(downloads).to be_empty
  end

  it 'rejects duplicate record selections instead of overwriting an entry inside the ZIP' do
    expect(provider).not_to receive(:recording)
    submit(selection + selection)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('invalid_recording_archive')
  end

  it 'rejects empty malformed unsafe or oversized item collections before provider reads' do
    expect(provider).not_to receive(:recording)
    [[], false, nil, {}, Array.new(21) { selection.first }, [selection.first.merge('recording_id' => '../1')]].each do |items|
      submit(items)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.fetch('error')).to eq('invalid_recording_archive')
    end
    expect(downloads).to be_empty
  end

  it 'refuses client-selected authority fields or raw storage locators in the request' do
    expect(provider).not_to receive(:recording)
    submit(selection, user_id: actor.id)
    expect(response).to have_http_status(:unprocessable_entity)
    submit([selection.first.merge('url' => 'https://example.invalid/private.wav')])
    expect(response).to have_http_status(:unprocessable_entity)
    expect(downloads).to be_empty
  end

  it 'refuses a selected call that no longer has a recording before reading any bytes' do
    record.update!(has_recording: false)
    expect(provider).not_to receive(:recording)
    submit
    expect(response).to have_http_status(:not_found)
    expect(downloads).to be_empty
  end

  it 'does not release a partial ZIP or successful download audits when the second provider read fails' do
    items = two_items
    allow(provider).to receive(:recording).with(second_source.first).and_raise(Pabx::Error, 'TIMEOUT')
    submit(items)
    expect(response).to have_http_status(:service_unavailable)
    expect(response.parsed_body.fetch('error')).to eq('recording_archive_provider_unavailable')
    expect(response.media_type).not_to eq('application/zip')
    expect(downloads).to be_empty
  end

  it 'reauthorizes a withdrawn download right after provider I/O instead of releasing already fetched bytes' do
    allow(provider).to receive(:recording) do
      role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
      { body: audio, content_type: 'audio/wav' }
    end
    submit
    expect(response).to have_http_status(:unauthorized)
    expect(downloads).to be_empty
  end

  it 'reauthorizes corporate unit coverage after provider I/O' do
    allow(provider).to receive(:recording) do
      account.jrc_crm_user_business_units.where(user: actor).find_each { |row| row.update!(active: false) }
      { body: audio, content_type: 'audio/wav' }
    end
    submit
    expect(response).to have_http_status(:not_found)
    expect(downloads).to be_empty
  end

  it 'withholds the whole package if the native provider credentials change while media is fetched' do
    allow(provider).to receive(:recording) do
      integration.update!(pabx_password: 'synthetic-replaced-archive-password')
      { body: audio, content_type: 'audio/wav' }
    end
    submit
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('recording_archive_source_changed')
    expect(downloads).to be_empty
  end

  it 'withholds bytes if the selected private recording reference changes during provider I/O' do
    allow(provider).to receive(:recording) do
      record.update!(recording_reference: '/var/spool/asterisk/monitor/8/synthetic-replaced.wav')
      { body: audio, content_type: 'audio/wav' }
    end
    submit
    expect(response).to have_http_status(:conflict)
    expect(response.media_type).not_to eq('application/zip')
    expect(downloads).to be_empty
  end

  it 'enforces the aggregate byte bound before release and retains all original source records' do
    items = two_items
    stub_const('JrcContactCenter::RecordingArchiveInput::MAX_BYTES', audio.bytesize)
    submit(items)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('recording_archive_limit_exceeded')
    expect(downloads).to be_empty
    expect(TelephonyCallRecord.where(id: items.map { |item| item.fetch('recording_id') }).count).to eq(2)
  end

  it 'refuses unidentified generic media rather than producing an executable or guessed archive entry' do
    allow(provider).to receive(:recording).and_return(body: 'SYNTHETIC invalid binary', content_type: 'application/octet-stream')
    submit
    expect(response).to have_http_status(:service_unavailable)
    expect(response.body).not_to include('SYNTHETIC invalid binary')
    expect(downloads).to be_empty
  end

  it 'rolls back native receipts after a simulated mandatory audit exception before delivery' do
    items = two_items
    allow(Audited.audit_class).to receive(:create!).and_call_original
    allow(Audited.audit_class).to receive(:create!).with(hash_including(auditable: second_source.first))
                                                   .and_raise(ActiveRecord::StatementInvalid, 'SYNTHETIC archive audit failure')
    submit(items)
    expect(response).to have_http_status(:service_unavailable)
    expect(response.parsed_body.fetch('error')).to eq('recording_archive_audit_unavailable')
    expect(response.media_type).not_to eq('application/zip')
    expect(downloads).to be_empty
  end

  it 'rechecks an account suspension before disclosing already fetched media' do
    allow(provider).to receive(:recording) do
      account.update!(status: :suspended)
      { body: audio, content_type: 'audio/wav' }
    end
    submit
    expect(response).to have_http_status(:unauthorized)
    expect(downloads).to be_empty
  end

  it 'rejects a mixed native tenant selection before any provider media read' do
    items = two_items
    second_source.first.update!(external_tenant: '9')
    expect(provider).not_to receive(:recording)
    submit(items)
    expect(response).to have_http_status(:not_found)
    expect(downloads).to be_empty
  end
end
