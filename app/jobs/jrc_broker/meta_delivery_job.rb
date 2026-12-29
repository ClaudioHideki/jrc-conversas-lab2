class JrcBroker::MetaDeliveryJob < JrcBroker::WebhookObligationJob
  private

  def obligation_model
    JrcBrokerMetaDelivery
  end

  def dispatch(row, token, campaign_recovery_token:)
    # A provider receipt can reach Rails before the previous worker commits
    # its webhook ACK. Recover that lease without repeating the callback.
    proof = row.message.content_attributes.to_h['jrc_broker_outbound'].to_h
    if %w[SENT DELIVERED READ].include?(proof['state']) && row.valid_receipt_context?
      return settle(row, token, state: 'delivered', last_error_code: nil)
    end

    super
  end

  def settle(row, token, **attributes)
    # Keep just the stable reference and outcome after a terminal decision.
    attributes[:payload] = {} if %w[delivered failed rejected].include?(attributes[:state])
    super(row, token, **attributes)
  end

  def fail_message(row, error)
    row.message.with_lock do
      proof = row.message.content_attributes.to_h['jrc_broker_outbound'].to_h
      next if %w[SENT DELIVERED READ].include?(proof['state'])

      JrcBroker::WebhookDelivery.new(row.message).handle_failure(error)
    end
  end
end
