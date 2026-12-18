# frozen_string_literal: true

# Extend the existing API only for the new native in-app type. Never allow a
# polymorphic ID, account membership or cached inbox row to authorize a target.
module JrcContactCenter::EndingNotificationController
  private

  def set_primary_actor
    return super unless params[:primary_actor_type] == JrcContactCenter::EndingActions::NativeNotifications::ACTOR

    @primary_actor = JrcContactCenter::EndingActions::NativeNotifications.actor!(
      account: Current.account, user: Current.user, id: params[:primary_actor_id]
    )
  end

  def fetch_notification
    super
    return unless @notification.contact_center_ending_action?

    raise ActiveRecord::RecordNotFound unless @notification.visible_to_user?
  end

  def notification_payload
    return @notification.push_event_data if @notification.contact_center_ending_action?

    super
  end
end
