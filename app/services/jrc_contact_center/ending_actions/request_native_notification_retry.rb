# frozen_string_literal: true

# An explicit fresh review of one refused notice only. This never creates a new
# native destination attempt or replays a successful CRM/SD/Project effect.
class JrcContactCenter::EndingActions::RequestNativeNotificationRetry
  REVIEW_FIELDS = %w[expected_execution_id expected_lock_version expected_result_code].freeze

  def initialize(account:, member:, qualification_id:, delivery_id:, review:)
    @account = account
    @member = member
    @qualification_id = qualification_id
    @delivery_id = delivery_id
    @review = review
  end

  def call
    validate_review!
    raise JrcContactCenter::OperationError, 'ending_execution_requires_independent_transaction' if Account.connection.transaction_open?

    origin_id, caller_id, caller_user_id = reviewed_source_identity
    JrcContactCenter::EndingActions::OriginalActorContext.new(account: @account, origin_id: origin_id).call do |member, origin|
      same = member.id == caller_id && member.user_id == caller_user_id && origin.source_qualification_id.to_s == @qualification_id.to_s
      raise Pundit::NotAuthorizedError unless same

      retry_selected!(member, origin)
    end
  end

  private

  def reviewed_source_identity
    JrcContactCenter::EndingActions::HistoryContext.new(
      account: @account, member: @member, qualification_id: @qualification_id
    ).call do |member, qualification|
      origins = JrcContactCenter::EndingActionOrigin.where(account: @account, source_qualification_id: qualification.id)
      executions = JrcContactCenter::EndingDestinationExecution.where(account: @account, origin_id: origins.select(:id))
      row = JrcContactCenter::EndingNotificationDelivery.where(account: @account, execution_id: executions.select(:id)).find(@delivery_id)
      execution = executions.find(row.execution_id)
      original = origins.find(execution.origin_id)
      own = original.actor_account_user_id == member.id && original.actor_user_id == member.user_id
      raise Pundit::NotAuthorizedError unless own

      [original.id, member.id, member.user_id]
    end
  end

  def retry_selected!(member, origin)
    executions = JrcContactCenter::EndingDestinationExecution.where(account: @account, origin_id: origin.id)
    row = JrcContactCenter::EndingNotificationDelivery.where(account: @account, execution_id: executions.select(:id)).lock.find(@delivery_id)
    execution = executions.find(row.execution_id)
    verify_review!(row)
    JrcContactCenter::EndingActions::NativeNotificationAuthority.new(account: @account, member: member, origin: origin, execution: execution).call
    JrcContactCenter::EndingActions::NativeNotificationRecipient.new(account: @account, member: member).call(execution: execution) do
      before = row.attributes.slice('state', 'result_code', 'attempt_count', 'lock_version')
      row.update!(state: 'pending', result_code: nil)
      JrcContactCenter::EndingActions::NativeNotificationAudit.call(delivery: row, member: member, before: before)
    end
    row
  end

  def verify_review!(row)
    expected = @review.values_at('expected_execution_id', 'expected_lock_version', 'expected_result_code')
    actual = [row.execution_id.to_s, row.lock_version, row.result_code]
    allowed = %w[failed blocked].include?(row.state) && row.result_code != 'deactivated'
    return if allowed && actual == expected

    raise JrcContactCenter::OperationError.new('ending_pending_review_changed', status: :conflict)
  end

  def validate_review!
    valid = @review.is_a?(Hash) && @review.keys.all?(String) && @review.keys.sort == REVIEW_FIELDS
    valid &&= valid_review_values?
    raise JrcContactCenter::OperationError, 'invalid_ending_pending_review' unless valid
  end

  def valid_review_values?
    execution = @review['expected_execution_id']
    revision = @review['expected_lock_version']
    results = JrcContactCenter::EndingNotificationDelivery::RESULTS - %w[completed deactivated]
    execution.is_a?(String) && execution.match?(/\A[1-9][0-9]{0,18}\z/) &&
      revision.is_a?(Integer) && revision.between?(0, 2_147_483_647) && results.include?(@review['expected_result_code'])
  end
end
