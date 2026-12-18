# frozen_string_literal: true

# Closed native audit metadata only. No customer text, provider payload,
# exception message, credentials or private target title enters this receipt.
class JrcContactCenter::EndingActions::NativeNotificationAudit
  COMMENT = 'jrc_contact_center_ending_notification_delivery'

  def self.call(delivery:, member:, before:)
    Audited.audit_class.create!(
      auditable: delivery, associated: delivery.account, user: member&.user, action: 'update',
      comment: COMMENT, audited_changes: {
        'state' => [before.fetch('state'), delivery.state], 'execution_id' => delivery.execution_id,
        'attempt_count' => [before.fetch('attempt_count'), delivery.attempt_count],
        'result_code' => [before.fetch('result_code'), delivery.result_code],
        'lock_version' => [before.fetch('lock_version'), delivery.lock_version],
        'recipient_account_user_id' => delivery.recipient_account_user_id,
        'notification_id' => delivery.notification_id
      }
    )
  end
end
