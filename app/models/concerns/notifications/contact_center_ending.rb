# frozen_string_literal: true

# The same native Notification keeps its lifecycle, read/snooze/delete API and
# feed. Every other notification type delegates unchanged to the native model.
module Notifications::ContactCenterEnding
  def visible_to_user?
    return JrcContactCenter::EndingActions::NativeNotifications.visible?(self) if contact_center_ending_action?

    super
  end

  def push_event_data
    return JrcContactCenter::EndingActions::NativeNotifications.payload(self) if contact_center_ending_action?

    super
  end

  def push_message_title
    if contact_center_ending_action?
      return visible_to_user? ? I18n.t('notifications.notification_title.contact_center_ending_action') : ''
    end

    super
  end

  def push_message_body
    return visible_to_user? ? I18n.t('notifications.contact_center_ending_action_body') : '' if contact_center_ending_action?

    super
  end

  private

  def process_notification_delivery
    return if contact_center_ending_action? # In-app only, like the existing native domain projections.

    super
  end
end
