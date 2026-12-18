# frozen_string_literal: true

# Reuses the attested original actor and the exact authorized native recording.
# The processor's guard calls current! only inside QualityReviewSource's short
# account transaction. No transaction or grant survives across external IO.
class JrcContactCenter::EndingActions::NicoSourceAuthority
  attr_reader :member, :recording_id, :call_id
  attr_writer :invocation

  def initialize(account:, attempt:)
    @account = account
    @attempt = attempt
  end

  def resolve!
    with_actor do |member, origin|
      call = JrcContactCenter::CallSession.where(account: @account).find(origin.call_session_id)
      reader = JrcContactCenter::RecordedCalls.new(account: @account, member: member)
      record = reader.records.find_by!(external_unique_id: call.external_session_id)
      authorized, authorized_call = reader.find(record.id, action: :listen)
      @member = member
      @recording_id = authorized.id
      @call_id = authorized.external_unique_id
      current!(authorized, authorized_call)
    end
    self
  end

  def with_actor(&)
    JrcContactCenter::EndingActions::OriginalActorContext.new(account: @account, origin_id: @attempt.origin_id).call do |member, origin|
      JrcContactCenter::EndingActions::SelectedDestinationAuthority.new(
        account: @account, member: member, origin: origin, attempt: @attempt
      ).call
      yield member, origin
    end
  end

  def current!(record, call)
    origin = JrcContactCenter::EndingActionOrigin.where(account: @account).find(@attempt.origin_id)
    member = @account.account_users.find_by!(id: origin.actor_account_user_id, user_id: origin.actor_user_id)
    JrcContactCenter::EndingActions::SelectedDestinationAuthority.new(
      account: @account, member: member, origin: origin, attempt: @attempt
    ).call
    raise ActiveRecord::RecordNotFound unless own_source?(record, call, origin)
    return true unless @invocation

    verify_invocation!(record, call)
  end

  def validate_previous_invocation!(previous)
    return unless previous

    record, call = JrcContactCenter::RecordedCalls.new(account: @account, member: @member).find(@recording_id, action: :listen)
    verify_invocation!(record, call, previous)
  end

  def integration_sha256
    Pabx::Settings.new(@account.telephony_integration).fingerprint
  end

  private

  def own_source?(record, call, origin)
    record.id == @recording_id && record.account_id == @account.id && record.external_unique_id == @call_id &&
      call.id == origin.call_session_id && call.current_unit_id == origin.unit_id && call.current_queue_id == origin.queue_id
  end

  def verify_invocation!(record, call, invocation = @invocation)
    query = ApplicationRecord.sanitize_sql_array(['SELECT cc_ending_nico_source(?, ?, ?)::text', @account.id, call.id, record.id])
    current = JSON.parse(ApplicationRecord.connection.select_value(query).to_s)
    valid = current == invocation.source_evidence && invocation.recording_id == record.id &&
            invocation.call_session_id == call.id && invocation.external_call_id == record.external_unique_id &&
            ActiveSupport::SecurityUtils.secure_compare(integration_sha256, invocation.integration_sha256)
    raise JrcContactCenter::OperationError.new('quality_analysis_source_changed', status: :conflict) unless valid

    true
  end
end
