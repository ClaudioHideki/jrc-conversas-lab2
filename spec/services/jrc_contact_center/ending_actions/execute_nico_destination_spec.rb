# frozen_string_literal: true

require 'rails_helper'
require 'timeout'

RSpec.describe JrcContactCenter::EndingActions::ExecuteNicoDestination, :pabx do
  self.use_transactional_tests = false
  include_context 'with native ending Nico destination'

  it 'runs under current nonadministrator permissions and preserves the independent ACW' do
    row = nico_attempt
    before = qualification.reload.attributes
    outcome = run_native_nico_attempt(row)
    expect(outcome).to have_attributes(outcome: 'succeeded', result_code: 'completed')
    expect(member.reload).not_to be_administrator
    expect(role.permissions).not_to include('jrc_contact_center_quality_review')
    expect(qualification.reload.attributes).to eq(before)
    expect(SafeFetch).not_to have_received(:fetch)
  end

  it 'seals only bounded scoped analysis provenance without copying transcript or credentials' do
    row = nico_attempt
    run_native_nico_attempt(row)
    invocation = JrcContactCenter::EndingNicoInvocation.find_by!(account: account, attempt: row)
    receipt = JrcContactCenter::EndingNicoReceipt.find_by!(account: account, invocation: invocation)
    snapshot = JrcContactCenter::QualityAnalysisSnapshot.new(analysis: analysis, authorized_call_id: record.external_unique_id)
    expect(invocation).to have_attributes(recording_id: record.id, call_session_id: source_call.id,
                                          external_call_id: record.external_unique_id)
    expect(receipt.analysis_sha256).to eq(snapshot.sha256)
    expect(receipt.observed_audio_sha256).to eq(Digest::SHA256.hexdigest(audio))
    expect(receipt.attributes.to_json).not_to include('SYNTHETIC private transcript', 'synthetic-password')
  end

  it 'resolves a completed Nico receipt through the existing authorized recording route' do
    outcome = run_native_nico_attempt
    receipt = JrcContactCenter::EndingNicoReceipt.where(account: account).sole
    expect(outcome.execution).to have_attributes(target_type: 'JrcContactCenter::EndingNicoReceipt', target_id: receipt.id)
    expect(JrcContactCenter::EndingActions::DestinationTargetReference.new(member: member).call(outcome.execution))
      .to eq(kind: 'nico_analysis', id: record.id.to_s, call_session_id: source_call.id.to_s)
  end

  it 'acknowledges a terminal redelivery without another admission, provider call, analysis or receipt' do
    first = run_native_nico_attempt
    expect(run_native_nico_attempt.id).to eq(first.id)
    expect(JrcContactCenter::EndingNicoInvocation.where(account: account).count).to eq(1)
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).count).to eq(1)
    expect(openai).to have_received(:transcribe_with_timing!).once
    expect(pabx).to have_received(:recording).once
  end

  it 'does not rerun an uncertain previously admitted external request automatically' do
    row = nico_attempt
    JrcContactCenter::EndingNicoInvocation.create!(
      account: account, attempt: row, recording_id: record.id, integration_sha256: Pabx::Settings.new(integration).fingerprint
    )
    result = run_native_nico_attempt(row)
    expect(result).to have_attributes(outcome: 'failed', result_code: 'destination_failure')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(pabx).not_to have_received(:recording)
  end

  it 'does not reuse a prior admission or cached analysis after its native recording source changes' do
    row = nico_attempt
    JrcContactCenter::EndingNicoInvocation.create!(
      account: account, attempt: row, recording_id: record.id, integration_sha256: Pabx::Settings.new(integration).fingerprint
    )
    record.update!(recording_reference: '/var/spool/asterisk/monitor/8/synthetic-source-changed.wav')
    persisted_analysis[:value] = analysis
    expect(run_native_nico_attempt(row).outcome).to eq('blocked')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(pabx).not_to have_received(:recording)
  end

  it 'recovers an already persisted scoped analysis after an interrupted owner without generating it again' do
    row = nico_attempt
    JrcContactCenter::EndingNicoInvocation.create!(
      account: account, attempt: row, recording_id: record.id, integration_sha256: Pabx::Settings.new(integration).fingerprint
    )
    persisted_analysis[:value] = analysis
    result = run_native_nico_attempt(row)
    expect(result.outcome).to eq('succeeded')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).sole.observed_audio_sha256).to be_nil
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(pabx).not_to have_received(:recording)
  end

  it 'refuses a late result after the current listening permission is withdrawn during external IO' do
    allow(openai).to receive(:transcribe_with_timing!) do
      role.update!(permissions: role.permissions - ['jrc_contact_center_recordings_listen'])
      { text: 'SYNTHETIC private transcript', timing: nil }
    end
    result = run_native_nico_attempt
    expect(result).to have_attributes(outcome: 'blocked', result_code: 'authorization_denied')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
    expect(supabase).not_to have_received(:save_analysis!)
  end

  it 'keeps old pending work permanently blocked after a rule deactivation and subsequent reactivation' do
    row = nico_attempt
    allow(openai).to receive(:transcribe_with_timing!) do
      publish_typed_schema_definition('active' => false, 'destination_schema_version' => 3)
      { text: 'SYNTHETIC private transcript', timing: nil }
    end
    expect(run_native_nico_attempt(row)).to have_attributes(outcome: 'blocked', result_code: 'deactivated')
    publish_typed_schema_definition('active' => true, 'destination_schema_version' => 3)
    expect(run_native_nico_attempt(row).outcome).to eq('blocked')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
    expect(supabase).not_to have_received(:save_analysis!)
  end

  it 'rejects a changed native recording source before accepting a persistence receipt' do
    allow(openai).to receive(:transcribe_with_timing!) do
      record.update!(recording_reference: '/var/spool/asterisk/monitor/8/synthetic-replaced.wav')
      { text: 'SYNTHETIC private transcript', timing: nil }
    end
    expect(run_native_nico_attempt.outcome).to eq('blocked')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
    expect(supabase).not_to have_received(:save_analysis!)
  end

  it 'does not claim success for a provider response whose scoped persisted analysis is absent' do
    allow(supabase).to receive(:save_analysis!).and_return(nil)
    expect(run_native_nico_attempt).to have_attributes(outcome: 'failed', result_code: 'destination_failure')
    expect(JrcContactCenter::EndingDestinationExecution.where(account: account)).to be_empty
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
  end

  it 'keeps the native Project action available when the optional Nico provider configuration disappears' do
    original = typed_origin
    typed_readiness
    allow(openai).to receive(:configured?).and_return(false)
    preview = JrcContactCenter::EndingActions::ManualDestinationPreview.new(
      account: account, member: member, origin: original
    ).call
    expect(preview.map { |item| item.fetch('destination_kind') }).to eq(['project_task'])
    expect(JrcContactCenter::EndingDestinationAttempt.where(account: account)).to be_empty
    expect(openai).not_to have_received(:transcribe_with_timing!)
    expect(pabx).not_to have_received(:recording)
  end

  it 'preserves a native Project sibling when the optional Nico destination fails' do
    row = nico_attempt
    sibling = request_native_nico_destination('project_task')
    allow(openai).to receive(:transcribe_with_timing!).and_raise(
      JrcVoiceQuality::TranscriptionError.new('SYNTHETIC provider unavailable', code: :openai_not_configured)
    )
    expect(run_native_nico_attempt(row).outcome).to eq('failed')
    expect(run_native_nico_attempt(sibling).outcome).to eq('succeeded')
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(row.reload.outcome.outcome).to eq('failed')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
  end

  it 'serializes real PostgreSQL owners without marking the active sibling delivery failed or duplicating analysis' do
    row = nico_attempt
    entered = Queue.new
    release = Queue.new
    allow(openai).to receive(:transcribe_with_timing!) do
      verify_independent_nico_io!
      entered << ApplicationRecord.connection.select_value('SELECT pg_backend_pid()')
      release.pop
      { text: 'SYNTHETIC private transcript', timing: nil }
    end
    first = Thread.new { ApplicationRecord.connection_pool.with_connection { run_native_nico_attempt(row) } }
    begin
      owner_pid = Timeout.timeout(15) { entered.pop }
      expect(owner_pid).not_to eq(ApplicationRecord.connection.select_value('SELECT pg_backend_pid()'))
      expect(run_native_nico_attempt(row)).to be_nil
      expect(row.reload.outcome).to be_nil
      expect(JrcContactCenter::EndingNicoInvocation.where(account: account).count).to eq(1)
    ensure
      release << true
      raise 'Owned native Nico concurrency worker did not finish' unless first.join(20)
    end
    expect(first.value.outcome).to eq('succeeded')
    expect(openai).to have_received(:transcribe_with_timing!).once
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).count).to eq(1)
  end

  it 'withdraws a successful native target link after listening is revoked without rewriting the receipt or outcome' do
    outcome = run_native_nico_attempt
    receipt = JrcContactCenter::EndingNicoReceipt.where(account: account).sole.attributes
    role.update!(permissions: role.permissions - ['jrc_contact_center_recordings_listen'])
    expect(JrcContactCenter::EndingActions::DestinationTargetReference.new(member: member).call(outcome.execution)).to be_nil
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).sole.attributes).to eq(receipt)
    expect(outcome.reload.outcome).to eq('succeeded')
  end

  it 'blocks a late Nico result when the source unit is inactivated during provider IO' do
    allow(openai).to receive(:transcribe_with_timing!) do
      unit.update!(status: 'inactive')
      { text: 'SYNTHETIC private transcript', timing: nil }
    end
    expect(run_native_nico_attempt.outcome).to eq('blocked')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account)).to be_empty
    expect(supabase).not_to have_received(:save_analysis!)
  end

  it 'allows a fresh provider attempt only after the original agent reviews the exact uncertain predecessor' do
    first = nico_attempt
    JrcContactCenter::EndingNicoInvocation.create!(
      account: account, attempt: first, recording_id: record.id, integration_sha256: Pabx::Settings.new(integration).fingerprint
    )
    expect(run_native_nico_attempt(first).outcome).to eq('failed')
    retry_row = JrcContactCenter::EndingActions::RequestDestinationRetry.new(
      account: account, member: member, qualification_id: first.origin.source_qualification_id,
      attempt_id: first.id, request_key: SecureRandom.uuid,
      review: { 'confirmed' => true, 'expected_readiness_id' => first.readiness_id.to_s,
                'expected_request_id' => first.request_key, 'expected_version_id' => first.version_id.to_s,
                'expected_rule_sha256' => first.rule_sha256 }
    ).call
    expect(retry_row).to have_attributes(retry_of_id: first.id, effect_key: first.effect_key,
                                         retry_requested_by_account_user_id: member.id)
    expect(run_native_nico_attempt(retry_row).outcome).to eq('succeeded')
    expect(first.reload.outcome.outcome).to eq('failed')
    expect(openai).to have_received(:transcribe_with_timing!).once
    expect(JrcContactCenter::EndingNicoInvocation.where(account: account).count).to eq(2)
  end

  it 'enforces immutable Nico history in PostgreSQL without relying on model callbacks' do
    outcome = run_native_nico_attempt
    receipt = JrcContactCenter::EndingNicoReceipt.where(account: account).sole
    invocation = receipt.invocation
    [[:jrc_contact_center_ending_nico_receipts, receipt], [:jrc_contact_center_ending_nico_invocations, invocation]].each do |table, row|
      previous = row.attributes
      query = "UPDATE #{table} SET integrity_sha256 = '#{'0' * 64}' WHERE id = #{Integer(row.id)}"
      expect { ApplicationRecord.transaction(requires_new: true) { ApplicationRecord.connection.execute(query) } }
        .to raise_error(ActiveRecord::StatementInvalid, /immutable/)
      expect(row.reload.attributes).to eq(previous)
    end
    expect(outcome.reload.outcome).to eq('succeeded')
  end

  it 'refuses a foreign-account persistence receipt even when the caller supplies valid-looking analysis identifiers' do
    first = nico_attempt
    invocation = JrcContactCenter::EndingNicoInvocation.create!(
      account: account, attempt: first, recording_id: record.id, integration_sha256: Pabx::Settings.new(integration).fingerprint
    ).reload
    foreign = create(:account)
    expect do
      ApplicationRecord.transaction(requires_new: true) do
        JrcContactCenter::EndingNicoReceipt.create!(
          account: foreign, invocation_id: invocation.id, analysis_id: 'SYNTHETIC-analysis',
          registered_call_id: 'SYNTHETIC-registration', analysis_sha256: 'a' * 64
        )
      end
    end.to raise_error(ActiveRecord::StatementInvalid, /durable invocation required/)
    expect(JrcContactCenter::EndingNicoReceipt.where(account: foreign)).to be_empty
    expect(first.reload.outcome).to be_nil
  end

  it 'preserves Nico receipts when native account retirement is refused by existing business references' do
    run_native_nico_attempt
    invocations = JrcContactCenter::EndingNicoInvocation.where(account: account).order(:id).map(&:attributes)
    receipts = JrcContactCenter::EndingNicoReceipt.where(account: account).order(:id).map(&:attributes)
    expect do
      Account.transaction(requires_new: true) { account.destroy! }
    end.to raise_error(ActiveRecord::InvalidForeignKey, /jrc_contact_center_/)
    expect(Account.exists?(account.id)).to be(true)
    expect(JrcContactCenter::EndingNicoInvocation.where(account: account).order(:id).map(&:attributes)).to eq(invocations)
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).order(:id).map(&:attributes)).to eq(receipts)
  end

  it 'cannot delete a live technical scope root to erase sealed Nico history' do
    run_native_nico_attempt
    receipt = JrcContactCenter::EndingNicoReceipt.where(account: account).sole.attributes
    query = "DELETE FROM jrc_contact_center_ending_scope_accounts WHERE account_id = #{Integer(account.id)}"
    expect do
      ApplicationRecord.transaction(requires_new: true) { ApplicationRecord.connection.execute(query) }
    end.to raise_error(ActiveRecord::StatementInvalid, /account reference is immutable/)
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).sole.attributes).to eq(receipt)
  end

  it 'keeps Nico history while another empty synthetic account completes its native retirement' do
    run_native_nico_attempt
    receipt = JrcContactCenter::EndingNicoReceipt.where(account: account).sole.attributes
    other = create(:account)
    other_id = other.id
    other.delete
    expect(Account.exists?(other_id)).to be(false)
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).sole.attributes).to eq(receipt)
  end

  it 'does not require unrelated Projects privileges to run the already authorized Nico destination' do
    row = nico_attempt
    member.update!(jrc_projects_enabled: false)
    role.update!(permissions: role.permissions - %w[jrc_projects_project_view jrc_projects_task_create])
    expect(run_native_nico_attempt(row).outcome).to eq('succeeded')
    expect(JrcContactCenter::EndingNicoReceipt.where(account: account).count).to eq(1)
    expect(JrcProjects::Task.where(account: account)).to be_empty
  end

  context 'when classification is explicitly confirmed and ACW is still pending' do
    let(:nico_timing) { 'call_end' }
    let(:typed_origin) do
      original = origin
      JrcContactCenter::ConfirmEndingReason.new(account: account, member: member).call(
        qualification, attributes: { reason_code: 'SYNTHETIC_ORIGIN_REASON', outcome_code: '', notes: '' },
                       expected_revision: JrcContactCenter::QualificationDraftRevision.token(qualification),
                       request_key: SecureRandom.uuid
      )
      original.reload
    end

    it 'completes only its Nico destination and preserves all pending ACW values and native state' do
      row = nico_attempt
      before = qualification.reload.attributes
      expect(before.fetch('completed_at')).to be_nil
      expect(JrcContactCenter::EndingReasonConfirmation.where(account: account).count).to eq(1)
      expect(run_native_nico_attempt(row).outcome).to eq('succeeded')
      expect(qualification.reload.attributes).to eq(before)
      event = JrcContactCenter::AgentStateEvent.find_by!(account: account, external_event_id: "qualification:#{qualification.id}:pending")
      expect(event.ended_at).to be_nil
    end
  end
end
