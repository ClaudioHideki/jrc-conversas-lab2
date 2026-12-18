# frozen_string_literal: true

# One existing typed attempt, one durable external admission and one bounded
# persisted-analysis receipt. The native processor still owns recording access,
# account AI configuration, transcription, analysis and the shared per-call lock.
class JrcContactCenter::EndingActions::ExecuteNicoDestination
  def initialize(account:, attempt:)
    @account = account
    @attempt = attempt
  end

  def call
    raise JrcContactCenter::OperationError, 'ending_execution_requires_independent_transaction' if Account.connection.transaction_open?

    @source = JrcContactCenter::EndingActions::NicoSourceAuthority.new(account: @account, attempt: @attempt).resolve!
    JrcVoiceQuality::CallProcessingLock.new(account_id: @account.id, call_id: @source.call_id).call { run_owned }
  end

  private

  def run_owned
    terminal = @attempt.reload.outcome
    return terminal if terminal

    invocation, fresh = admit!
    @source.invocation = invocation
    processor = JrcContactCenter::NicoRecordingProcessor.new(
      account: @account, member: @source.member, recording_id: @source.recording_id,
      guard: ->(record, call) { @source.current!(record, call) }
    )
    processor.call if fresh
    snapshot, provenance = confirmed_analysis(processor)
    finish!(invocation, snapshot, provenance)
  end

  def confirmed_analysis(processor)
    # Recovered admissions only read persistence; an uncertain provider call is
    # never repeated automatically by another delivery or automatic rule.
    before = processor.provenance
    analysis = JrcVoiceQuality::SupabaseClient.new.find_analysis(account_id: @account.id, call_id: @source.call_id)
    after = processor.provenance
    raise JrcContactCenter::OperationError.new('quality_analysis_source_changed', status: :conflict) unless before == after

    unless analysis
      raise JrcVoiceQuality::PersistenceError.new('Resultado NICO nao confirmado; requer revisao antes de nova tentativa.',
                                                  code: :analysis_unconfirmed)
    end

    [JrcContactCenter::QualityAnalysisSnapshot.new(analysis: analysis, authorized_call_id: @source.call_id), after]
  end

  def admit!
    @source.with_actor do
      @attempt.reload
      existing = JrcContactCenter::EndingNicoInvocation.find_by(account: @account, attempt: @attempt)
      next [existing, false] if existing

      previous = JrcContactCenter::EndingNicoInvocation.where(account: @account, external_call_id: @source.call_id).order(:id).last
      @source.validate_previous_invocation!(previous)
      may_start = previous.nil? || (@attempt.retry_of_id == previous.attempt_id &&
                                    previous.attempt.effect_key == @attempt.effect_key)
      row = JrcContactCenter::EndingNicoInvocation.create!(
        account: @account, attempt: @attempt, recording_id: @source.recording_id, integration_sha256: @source.integration_sha256
      ).reload
      [row, may_start]
    end
  end

  def finish!(invocation, snapshot, provenance)
    @source.with_actor do
      existing = JrcContactCenter::EndingDestinationOutcome.find_by(account: @account, attempt: @attempt)
      next existing if existing

      recording, call = JrcContactCenter::RecordedCalls.new(account: @account, member: @source.member).find(@source.recording_id, action: :listen)
      @source.current!(recording, call)
      receipt = record_receipt!(invocation, snapshot, provenance)
      execution = JrcContactCenter::EndingDestinationExecution.create!(account: @account, attempt: @attempt, target_id: receipt.id).reload
      JrcContactCenter::EndingDestinationOutcome.create!(
        account: @account, attempt: @attempt, outcome: 'succeeded', result_code: 'completed', execution: execution
      ).reload
    end
  end

  def record_receipt!(invocation, snapshot, provenance)
    JrcContactCenter::EndingNicoReceipt.create!(
      account: @account, invocation: invocation, analysis_id: snapshot.data.fetch('id').to_s,
      registered_call_id: snapshot.data.fetch('chamada_id').to_s, analysis_sha256: snapshot.sha256,
      observed_audio_sha256: provenance.fetch('observed_audio_sha256')
    ).reload
  end
end
