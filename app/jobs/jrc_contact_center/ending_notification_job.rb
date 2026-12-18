# frozen_string_literal: true

# Internal IDs only. The executor resolves original actor, pinned source/rule,
# target and current responsible recipient afresh; job arguments are no grant.
class JrcContactCenter::EndingNotificationJob < ApplicationJob
  queue_as :default
  discard_on ActiveRecord::RecordNotFound

  def perform(account_id, delivery_id)
    account = Account.find_by(id: account_id)
    return unless account

    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery_id).call
  end
end
