# frozen_string_literal: true

# Message.status defaults to sent before the provider sees the message.
class JrcServiceDesk::MessageDeliveryState
  NATIVE_RECEIPT_CHANNELS = %w[Channel::Email Channel::Whatsapp Channel::TwilioSms].freeze

  def initialize(message)
    @message = message
  end

  def call
    return if @message.private? || !(@message.outgoing? || @message.template?)
    return api_delivery_state if @message.inbox.api?
    return 'queued' if awaiting_native_receipt?

    @message.status
  end

  private

  def awaiting_native_receipt?
    NATIVE_RECEIPT_CHANNELS.include?(@message.inbox.channel_type) && @message.sent? && @message.source_id.blank?
  end

  def api_delivery_state
    attributes = @message.display_content_attributes
    projection = attributes[JrcBroker::ProjectionReceipt::DISPLAY]
    return projection.fetch('state').downcase if projection

    receipt = attributes[JrcBroker::OutboundReceipt::KEY]
    return broker_delivery_state(receipt) if receipt.is_a?(Hash) && receipt['version'] == 1
    return 'unknown' if unconfirmed_api_delivery?(attributes)
    return 'failed' if @message.failed?

    @message.source_id.present? ? @message.status : 'unknown'
  end

  def unconfirmed_api_delivery?(attributes)
    attributes.values_at('jrc_broker_legacy_unconfirmed', 'jrc_direct_individual_receipt_required', Messages::DirectWaidRetryGuard::DISPLAY)
              .include?(true)
  end

  def broker_delivery_state(receipt)
    confirmed_state = verified_broker_state(receipt)
    return confirmed_state if confirmed_state

    proof = JrcBroker::WebhookDiagnostic.new(@message).read
    return 'failed' if JrcBroker::WebhookDiagnostic.rejected?(proof)
    return 'unknown' if proof['outcome'] == 'unknown' || @message.failed?
    return 'dispatching' if proof['accepted'] || proof['in_flight']

    'queued'
  end

  def verified_broker_state(receipt)
    state = receipt['state']
    return 'failed' if state == 'FAILED'
    return unless JrcBroker::OutboundReceipt::RANK.key?(state) && receipt.values_at('canonical_message_id', 'provider_message_id').all?(&:present?)

    state.downcase
  end
end
