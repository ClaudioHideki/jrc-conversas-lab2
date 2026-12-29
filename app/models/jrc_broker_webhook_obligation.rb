class JrcBrokerWebhookObligation < ApplicationRecord
  belongs_to :account
  belongs_to :message

  def self.capture!(message)
    return unless eligible?(message)

    binding = JrcBrokerInboxBinding.find_by(account_id: message.account_id, inbox_id: message.inbox_id)
    channel = message.inbox.channel
    return unless binding && channel.is_a?(Channel::Api) && channel.webhook_url.present?

    identity = campaign_identity(message).fetch(:delivery_id) { SecureRandom.uuid }
    mark_pending!(message, binding.integration_id, identity)
    create!(delivery_id: identity, account_id: message.account_id, message_id: message.id, inbox_id: message.inbox_id, binding_id: binding.id,
            integration_id: binding.integration_id, instance_id: binding.instance_id, url: channel.webhook_url,
            available_at: Time.current, payload: callback_payload(message))
  end

  def self.callback_payload(message)
    payload = message.webhook_data.merge(event: 'message_created')
    # The Broker compares the intent with the persisted message on a second read.
    payload[:content] = message.content if human_reply?(message)
    # A newly inserted conversation can still have a cached nil display_id
    # until Rails reads back the value allocated by PostgreSQL.
    payload[:conversation][:id] ||= Conversation.where(id: message.conversation_id, account_id: message.account_id, inbox_id: message.inbox_id)
                                                .pick(:display_id)
    payload
  end
  private_class_method :callback_payload

  # Meta channels do not have a QR instance. Share only the signed wire format.
  def self.prepare_meta_reply!(message, integration_id, identity)
    mark_pending!(message, integration_id, identity, meta: true)
    callback_payload(message)
  end

  def self.human_reply?(message)
    return false unless message.outgoing? && !message.private? && message.sender_type == 'User' && message.sender_id

    attributes = message.content_attributes
    additional = message.additional_attributes
    attributes['automation_rule_id'].nil? && attributes['jrc_broker_message_id'].nil? && !attributes['external_echo'] &&
      attributes['jrc_broker_historical'].to_s != 'true' && additional['jrc_broker_historical'].to_s != 'true' &&
      additional['campaign_id'].nil? && additional['jrc_campaign_broker'] != true
  end

  def self.mark_pending!(message, integration_id, identity, meta: false)
    outbound = { 'version' => 1, 'state' => 'PENDING', 'intent_id' => identity,
                 'integration_id' => integration_id, 'inbox_id' => message.inbox_id }
    # This runs in the message creation transaction, before message_created is dispatched.
    attributes = message.content_attributes.to_h.merge('jrc_broker_outbound' => outbound)
    attributes['jrc_meta_delivery_version'] = 1 if meta
    message.update_columns(content_attributes: attributes) # rubocop:disable Rails/SkipsModelValidations
  end
  private_class_method :mark_pending!

  def self.campaign_identity(message)
    return {} unless message.additional_attributes['jrc_campaign_broker'] == true

    identity = message.additional_attributes['jrc_campaign_webhook_delivery_id']
    identity.present? ? { delivery_id: identity } : {}
  end
  private_class_method :campaign_identity

  def self.eligible?(message)
    deliverable_message?(message) && message.webhook_sendable? && message.additional_attributes['jrc_campaign_evolution'] != true
  end

  def self.deliverable_message?(message)
    native_csat = message.template? && message.input_csat? && message.sender_type.nil? && message.sender_id.nil?
    (message.outgoing? || native_csat) && !message.private?
  end

  def current_binding?
    JrcBrokerInboxBinding.uncached do
      JrcBrokerInboxBinding.exists?(id: binding_id, account_id: account_id, inbox_id: inbox_id,
                                    integration_id: integration_id, instance_id: instance_id) &&
        message.account_id == account_id && message.inbox_id == inbox_id && message.inbox.channel.webhook_url == url
    end
  end
end
