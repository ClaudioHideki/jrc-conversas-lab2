# frozen_string_literal: true

# One independently committed in-app effect. Replays never rerun the native
# CRM/Service Desk/Project action, recreate a dismissed notice or grant access.
class JrcContactCenter::EndingActions::ExecuteNativeNotification
  def initialize(account:, delivery_id:)
    @account = account
    @delivery_id = delivery_id
  end

  def call
    @delivery = nil
    raise JrcContactCenter::OperationError, 'ending_execution_requires_independent_transaction' if Account.connection.transaction_open?

    @delivery = JrcContactCenter::EndingNotificationDelivery.find_by(account: @account, id: @delivery_id)
    return @delivery unless @delivery&.state == 'pending'

    @execution = JrcContactCenter::EndingDestinationExecution.where(account: @account).find(@delivery.execution_id)
    JrcContactCenter::EndingActions::OriginalActorContext.new(account: @account, origin_id: @execution.origin_id).call do |member, origin|
      process!(member, origin)
    end
  rescue StandardError => e
    raise unless @delivery

    append_failure!(e)
  end

  private

  def process!(member, origin)
    @delivery.lock!
    return @delivery unless @delivery.state == 'pending'

    authorize!(member, origin)
    JrcContactCenter::EndingActions::NativeNotificationRecipient.new(account: @account, member: member).call(execution: @execution) do |owner|
      deliver!(member, owner)
    end
  end

  def authorize!(member, origin)
    JrcContactCenter::EndingActions::NativeNotificationAuthority.new(account: @account, member: member, origin: origin, execution: @execution).call
  end

  def deliver!(member, owner)
    before = @delivery.attributes.slice('state', 'result_code', 'attempt_count', 'lock_version')
    notice = Notification.create!(account: @account, user: owner.user, primary_actor: @execution,
                                  notification_type: :contact_center_ending_action, meta: { 'origin' => 'native_ending_action' })
    stamp = Time.current
    @delivery.update!(state: 'delivered', attempt_count: @delivery.attempt_count + 1, result_code: 'completed',
                      last_attempted_at: stamp, delivered_at: stamp, recipient_account_user_id: owner.id,
                      recipient_user_id: owner.user_id, notification_id: notice.id)
    JrcContactCenter::EndingActions::NativeNotificationAudit.call(delivery: @delivery, member: member, before: before)
    @delivery
  end

  def append_failure!(error)
    @account.with_lock('FOR NO KEY UPDATE') do
      row = JrcContactCenter::EndingNotificationDelivery.lock.find_by(account: @account, id: @delivery.id)
      next row unless row&.state == 'pending'

      before = row.attributes.slice('state', 'result_code', 'attempt_count', 'lock_version')
      state, code = failure(error)
      row.update!(state: state, result_code: code, attempt_count: row.attempt_count + 1, last_attempted_at: Time.current)
      member = original_audit_member
      JrcContactCenter::EndingActions::NativeNotificationAudit.call(delivery: row, member: member, before: before)
      row
    end
  end

  def original_audit_member
    return unless @execution

    @account.account_users.find_by(id: @execution.actor_account_user_id, user_id: @execution.actor_user_id)
  end

  def failure(error)
    case error
    when Pundit::NotAuthorizedError then %w[blocked authorization_denied]
    when ActiveRecord::RecordNotFound then %w[blocked reference_unavailable]
    when JrcContactCenter::OperationError then operation_failure(error.code)
    else %w[failed delivery_failure]
    end
  end

  def operation_failure(code)
    case code
    when 'ending_action_pending_permanently_blocked' then %w[blocked deactivated]
    when 'ending_notification_recipient_unassigned' then %w[failed recipient_unassigned]
    else %w[blocked operation_unavailable]
    end
  end
end
