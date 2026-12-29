class JrcBroker::WebhookRecoveryJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    JrcBrokerWebhookObligation.where("(state = 'pending' AND available_at <= ?) OR (state = 'running' AND lease_until <= ?)",
                                     Time.current, Time.current).order(:id).limit(100).pluck(:id).each do |id|
      JrcBroker::WebhookObligationJob.perform_later(id)
    end
    scope = ENV['JRC_META_API_INBOX'].to_s.match(%r{\A([1-9]\d*)/([1-9]\d*)\z})
    return unless scope

    JrcBrokerMetaDelivery.where(account_id: scope[1], inbox_id: scope[2])
                         .where("(state = 'pending' AND available_at <= ?) OR (state = 'running' AND lease_until <= ?)",
                                Time.current, Time.current).order(:id).limit(100).pluck(:id).each do |id|
      JrcBroker::MetaDeliveryJob.perform_later(id)
    end
  end
end
