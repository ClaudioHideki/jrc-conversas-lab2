# frozen_string_literal: true

require 'redis'
require 'redis-client'

# Reuses the existing native worker/broker boundary. Failed and blocked receipts
# never re-enter the pending reconciler merely because a rule is enabled again.
class JrcContactCenter::EndingActions::DispatchNativeNotification
  def self.call(delivery)
    return false if delivery.class.connection.transaction_open?
    return false unless delivery.class.where(account_id: delivery.account_id, id: delivery.id, state: 'pending').exists?

    job = JrcContactCenter::EndingNotificationJob.perform_later(delivery.account_id, delivery.id)
    pending_warning(delivery, 'not_enqueued') unless job
    job || false
  rescue ActiveJob::EnqueueError, Redis::BaseError, RedisClient::Error => e
    pending_warning(delivery, e.class.name)
    false
  end

  def self.pending_warning(delivery, code)
    Rails.logger.warn({ event: 'ending_notification_delivery_pending', account_id: delivery.account_id,
                        delivery_id: delivery.id, error_class: code }.to_json)
  end
  private_class_method :pending_warning
end
