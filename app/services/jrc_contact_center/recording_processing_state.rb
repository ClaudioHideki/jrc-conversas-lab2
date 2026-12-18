# frozen_string_literal: true

# Provider I/O runs outside the Account lock. The original authenticated actor,
# current recording/call and connection are checked again before rendering.
class JrcContactCenter::RecordingProcessingState
  def initialize(account:, member:, actor_id:)
    @account = account
    @member = member
    @actor_id = actor_id
    @source = JrcContactCenter::QualityReviewSource.new(account: account, member: member, action: :recordings_listen)
  end

  def call(record_id)
    before = @source.with_record(record_id) { |record, call| identity(record, call) }
    state = JrcVoiceQuality::CallProcessingReader.new.call(account_id: @account.id, call_id: before.fetch(:call_id))
    @source.with_record(record_id) do |record, call|
      raise JrcContactCenter::OperationError.new('quality_analysis_source_changed', status: :conflict) unless identity(record, call) == before

      yield(state || 'not_reported', record.id.to_s)
    end
  end

  private

  def identity(record, call)
    valid = @member.user_id == @actor_id && @member.account_id == @account.id && @member.user.active_for_authentication?
    raise Pundit::NotAuthorizedError unless valid

    integration = @account.telephony_integration
    { call_id: record.external_unique_id, record: record.attributes.slice(*JrcContactCenter::QualityReviewSource::RECORD_FIELDS),
      call: [call.id, call.current_unit_id, call.current_queue_id],
      connection: [integration.id, Pabx::Settings.new(integration).fingerprint] }
  end
end
