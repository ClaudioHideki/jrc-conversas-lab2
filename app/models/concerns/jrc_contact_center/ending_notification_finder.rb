# frozen_string_literal: true

# Keep native pagination and counts on the same currently authorized relation.
module JrcContactCenter::EndingNotificationFinder
  private

  def find_all_notifications
    super
    @notifications = JrcContactCenter::EndingActions::NativeNotifications.restrict(@notifications)
  end
end
