# frozen_string_literal: true

# A bounded part of the existing authorized ending history, not an inbox or
# recipient directory. No private target title, recipient identity or raw error.
class JrcContactCenter::EndingActions::NativeNotificationProjection
  def initialize(member:)
    @member = member
    @account = member.account
  end

  def call(execution)
    return unless execution && execution.account_id == @account.id
    return unless JrcContactCenter::EndingActions::DestinationTargetReference.new(member: @member).call(execution)

    row = JrcContactCenter::EndingNotificationDelivery.find_by(account: @account, execution_id: execution.id)
    return unless row

    { id: row.id.to_s, state: row.state, result_code: row.result_code, attempt_count: row.attempt_count,
      last_attempted_at: row.last_attempted_at&.iso8601, delivered_at: row.delivered_at&.iso8601,
      review: retry_review(row, execution) }
  end

  private

  def retry_review(row, execution)
    return unless %w[failed blocked].include?(row.state) && row.result_code != 'deactivated'

    origin = JrcContactCenter::EndingActionOrigin.where(account: @account).find(execution.origin_id)
    return unless origin.actor_account_user_id == @member.id && origin.actor_user_id == @member.user_id

    JrcContactCenter::EndingActions::NativeNotificationAuthority.new(account: @account, member: @member, origin: origin, execution: execution).call
    JrcContactCenter::EndingActions::NativeNotificationRecipient.new(account: @account, member: @member).call(execution: execution) do
      { expected_execution_id: execution.id.to_s, expected_lock_version: row.lock_version, expected_result_code: row.result_code }
    end
  rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError, JrcContactCenter::OperationError
    nil
  end
end
