# frozen_string_literal: true

# Real native accounts, rules, original qualifications, permissions and PostgreSQL.
# Only external PABX media and AI/persistence clients are substituted. This is
# internal integration proof, never external PABX/AI homologation.
RSpec.shared_context 'with native ending Nico destination' do
  include_context 'with owned native voice analysis IO'
  include_context 'with native typed ending schema evidence'

  let(:role) do
    permissions = %w[
      jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_operate
      jrc_contact_center_recordings_view jrc_contact_center_recordings_listen
      jrc_projects_project_view jrc_projects_task_create
    ]
    create(:custom_role, account: account, permissions: permissions)
  end
  let(:nico_timing) { 'acw_completed' }
  let(:typed_version) do
    native = JrcContactCenter::EndingActionVersion.where(account: account).order(revision: :asc).first!
                                                  .definition.fetch('entries').first.fetch('actions').first
    publish_typed_schema_definition('destination_schema_version' => 3, 'timing' => nico_timing,
                                    'actions' => [native, { 'kind' => 'nico', 'parameters' => {} }])
  end
  let(:integration) do
    create(:telephony_integration, account: account, pabx_settings: pabx_settings(recording_lookup: 'link', sync_enabled: false,
                                                                base_url: "https://pbx-#{account.id}.example.test"),
                                   pabx_username: 'synthetic-ending-nico', pabx_password: 'synthetic-password')
  end
  let(:source_call) do
    now = Time.current
    JrcContactCenter::CallSession.create!(
      account: account, provider: Pabx::Settings::PROVIDER, external_session_id: "synthetic-ending-nico-#{SecureRandom.uuid}",
      correlation_id: SecureRandom.uuid, direction: 'inbound', status: 'connected', started_at: now, answered_at: now,
      current_unit: unit, current_queue: queue
    )
  end
  let(:record) do
    TelephonyCallRecord.create!(account: account, provider: Pabx::Settings::PROVIDER, external_tenant: '8', extension: '1410',
                                external_unique_id: source_call.external_session_id, synced_at: Time.current,
                                started_at: source_call.started_at, direction: 'inbound', status: 'answered',
                                caller: '551100000001', callee: '1410', has_recording: true,
                                recording_reference: '/var/spool/asterisk/monitor/8/synthetic-ending-nico.wav')
  end
  let(:analysis) do
    { id: 'SYNTHETIC-ending-analysis', chamada_id: 'SYNTHETIC-ending-registration', call_id: record.external_unique_id,
      resumo_conversa: 'SYNTHETIC bounded native result', texto_transcrito: 'SYNTHETIC private transcript',
      payload_completo: { 'oportunidades_melhoria' => [] }, nota_final: 0 }
  end
  let(:supabase) do
    instance_double(JrcVoiceQuality::SupabaseClient, configured?: true, update_call_status!: nil,
                                                     upsert_call!: { 'id' => 'SYNTHETIC-ending-registration' })
  end
  let(:openai) do
    instance_double(JrcVoiceQuality::OpenaiClient, configured?: true, transcription_model: 'SYNTHETIC-model',
                                                   analyze!: { 'resumo_conversa' => 'SYNTHETIC bounded native result', 'nota_final' => 0 })
  end
  let(:audio) do
    pcm = "\0".b * 1_600
    'RIFF'.b + [36 + pcm.bytesize].pack('V') + 'WAVEfmt '.b +
      [16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv') + 'data'.b + [pcm.bytesize].pack('V') + pcm
  end
  let(:pabx) { instance_double(Pabx::Provider) }
  let(:persisted_analysis) { { value: nil } }
  let(:nico_attempt) { request_native_nico_destination('nico') }

  def request_native_nico_destination(kind)
    original = typed_origin
    query = ApplicationRecord.sanitize_sql_array([
                                                   'SELECT cc_ending_destination_context(?, ?, ?, ?, ?)::text',
                                                   account.id, original.id, typed_readiness.id, 'SYNTHETIC_ORIGIN_RULE', kind
                                                 ])
    metadata = JSON.parse(ApplicationRecord.connection.select_value(query))
    JrcContactCenter::EndingActions::RequestManualDestination.new(
      account: account, member: member, qualification_id: original.source_qualification_id, origin_id: original.id,
      rule_code: 'SYNTHETIC_ORIGIN_RULE', destination_kind: kind, request_key: SecureRandom.uuid,
      review: { 'confirmed' => true, 'expected_readiness_id' => typed_readiness.id.to_s,
                'expected_version_id' => original.version_id.to_s, 'expected_rule_sha256' => metadata.fetch('rule_sha256') }
    ).call
  end

  # This assertion belongs to the actual provider invocation, not fixture setup.
  def verify_independent_nico_io!
    expect(Account.connection.transaction_open?).to be(false)
  end

  def run_native_nico_attempt(row = nico_attempt)
    JrcContactCenter::EndingActions::ExecuteDestinationAttempt.new(account: account, attempt_id: row.id).call
  end

  around do |example|
    job = JrcContactCenter::EndingDestinationJob
    previous = job._test_adapter
    job.enable_test_adapter(ActiveJob::QueueAdapters::TestAdapter.new)
    example.run
  ensure
    job&.enable_test_adapter(previous)
  end

  before do
    account.enable_features!('custom_roles')
    member.update!(role: :agent, custom_role: role,
                   jrc_projects_permissions: member.jrc_projects_permissions.merge('projects.project.view' => true, 'projects.task.create' => true))
    integration
    member.update!(created_at: 91.days.ago)
    create(:sip_credential, account: account, user: actor, enabled: true, extension: '1410',
                            call_history_extension: '1410', history_authorized_at: 90.days.ago)
    record
    allow(JrcVoiceQuality::SupabaseClient).to receive(:new).and_return(supabase)
    allow(JrcVoiceQuality::OpenaiClient).to receive(:new).with(account: account).and_return(openai)
    allow(Pabx::Provider).to receive(:new).with(integration).and_return(pabx)
    allow(Pabx::Client).to receive(:new) { raise 'Real external PABX client forbidden in synthetic ending tests' }
    allow(SafeFetch).to receive(:fetch) { raise 'Native ending source must not invent a recording URL' }
    allow(pabx).to receive(:recording).with(record) do
      verify_independent_nico_io!
      { body: audio, content_type: 'audio/wav' }
    end
    allow(supabase).to receive(:find_analysis).with(account_id: account.id, call_id: record.external_unique_id) do
      verify_independent_nico_io!
      persisted_analysis[:value]
    end
    allow(supabase).to receive(:save_transcription!) do
      verify_independent_nico_io!
    end
    allow(supabase).to receive(:save_analysis!) do
      verify_independent_nico_io!
      persisted_analysis[:value] = analysis
      nil
    end
    allow(openai).to receive(:transcribe_with_timing!) do
      verify_independent_nico_io!
      { text: 'SYNTHETIC private transcript', timing: nil }
    end
  end
end
