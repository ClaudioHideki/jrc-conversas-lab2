# frozen_string_literal: true

# Explicit bounded recovery of durable pending notices only. No account scan,
# periodic schedule, historical backfill or automatic retry of refused effects.
class JrcContactCenter::EndingNotificationReconcileJob < ApplicationJob
  queue_as :default
  discard_on ActiveRecord::RecordNotFound

  def perform(account_id, after_id = 0)
    account = Account.find(JrcServiceDesk::Input.id(account_id))
    rows = JrcContactCenter::EndingNotificationDelivery.where(account: account, state: 'pending')
    rows = rows.where('id > ?', Integer(after_id)).order(:id).limit(100)
    rows.each do |row|
      JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: row.id).call
    end
    rows.last&.id
  end
end
