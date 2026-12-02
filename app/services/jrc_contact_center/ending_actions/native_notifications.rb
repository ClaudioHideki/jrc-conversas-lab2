# frozen_string_literal: true

# Reuses the existing in-app feed. Only current native navigation data is
# exposed; no ending definition, call/customer body or private project title.
class JrcContactCenter::EndingActions::NativeNotifications
  TYPE = 'contact_center_ending_action'
  ACTOR = 'JrcContactCenter::EndingDestinationExecution'
  ORIGIN = 'native_ending_action'

  def self.visible?(notification)
    target(notification).present?
  end

  def self.restrict(relation)
    allowed = relation.where(notification_type: TYPE).filter_map { |notice| notice.id if visible?(notice) }
    relation.where.not(notification_type: TYPE).or(relation.where(id: allowed))
  end

  def self.actor!(account:, user:, id:)
    notice = Notification.where(account: account, user: user, notification_type: TYPE,
                                primary_actor_type: ACTOR, primary_actor_id: id).first!
    raise ActiveRecord::RecordNotFound unless visible?(notice)

    JrcContactCenter::EndingDestinationExecution.where(account: account).find(notice.primary_actor_id)
  end

  def self.payload(notification)
    reference = target(notification)
    return {} unless reference

    attributes = notification.attributes.slice('id', 'primary_actor_type', 'primary_actor_id', 'account_id', 'read_at', 'snoozed_until')
    attributes.merge(
      'notification_type' => TYPE, 'created_at' => notification.created_at.to_i,
      'last_activity_at' => notification.last_activity_at.to_i,
      'primary_actor' => { id: notification.primary_actor_id, account_id: notification.account_id, meta: {} },
      'secondary_actor' => nil, 'user' => { id: notification.user_id },
      'meta' => { 'origin' => ORIGIN, 'ending_target' => reference },
      'push_message_title' => I18n.t('notifications.notification_title.contact_center_ending_action'),
      'push_message_body' => I18n.t('notifications.contact_center_ending_action_body')
    )
  end

  def self.target(notification)
    return unless native_origin?(notification)

    AccountUser.uncached do
      account = Account.find(notification.account_id)
      next unless account.active?

      member = account.account_users.find_by!(user_id: notification.user_id)
      next unless member.user.reload.active_for_authentication?

      execution = JrcContactCenter::EndingDestinationExecution.where(account: account).find(notification.primary_actor_id)
      JrcContactCenter::EndingActions::DestinationTargetReference.new(member: member).call(execution)
    end
  rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError
    nil
  end

  def self.native_origin?(notification)
    notification.notification_type == TYPE && notification.primary_actor_type == ACTOR && notification.meta&.dig('origin') == ORIGIN
  end
  private_class_method :target, :native_origin?
end
