import { destinationHistoryRoute } from '../inbox/endingDestinationHistoryContract';

const identifier = value =>
  (typeof value === 'string' && /^[1-9]\d{0,18}$/.test(value)) ||
  (Number.isSafeInteger(value) && value > 0);

// Native target routes already validate their fixed kind and string IDs. No
// route, URL, current account or privilege is accepted from a notification body.
export const endingNotificationRoute = (notification, accountId) => {
  if (
    notification?.notification_type !== 'contact_center_ending_action' ||
    notification.primary_actor_type !==
      'JrcContactCenter::EndingDestinationExecution' ||
    notification.meta?.origin !== 'native_ending_action' ||
    !identifier(accountId) ||
    !identifier(notification.account_id) ||
    String(notification.account_id) !== String(accountId) ||
    !identifier(notification.primary_actor_id) ||
    !identifier(notification.primary_actor?.id) ||
    String(notification.primary_actor.id) !==
      String(notification.primary_actor_id) ||
    !identifier(notification.primary_actor.account_id) ||
    String(notification.primary_actor.account_id) !== String(accountId)
  )
    return null;

  return destinationHistoryRoute(notification.meta.ending_target, accountId);
};
