class JrcBrokerMetaDelivery < ApplicationRecord
  self.filter_attributes += [:binding_digest, :payload]
  belongs_to :account
  belongs_to :message

  def self.authorized_reply?(message)
    return false unless JrcBrokerWebhookObligation.human_reply?(message)

    conversation = message.conversation
    conversation.account_id == message.account_id && conversation.inbox_id == message.inbox_id &&
      conversation.assignee_id == message.sender_id && JrcBroker::MetaApiInbox.eligible?(conversation, message.sender_id)
  end

  def self.capture!(message)
    return unless JrcBrokerWebhookObligation.human_reply?(message)

    binding = JrcBroker::MetaApiInbox.current_binding(message.inbox)
    unless binding && authorized_reply?(message) && message.webhook_sendable? && JrcBroker::MetaApiInbox.window_open?(message.conversation)
      raise JrcBroker::WebhookDelivery::ContextChanged
    end

    identity = SecureRandom.uuid
    payload = JrcBrokerWebhookObligation.prepare_meta_reply!(message, binding.fetch(:integration_id), identity)
    create!(**binding, delivery_id: identity, account_id: message.account_id, message_id: message.id, inbox_id: message.inbox_id,
            team_id: message.conversation.team_id, available_at: Time.current, payload: payload)
  end

  def valid_receipt_context?
    return false unless message.account_id == account_id && message.inbox_id == inbox_id

    intent = message.content_attributes.to_h['jrc_broker_outbound'].to_h
    intent['intent_id'] == delivery_id && intent['integration_id'] == integration_id && intent['inbox_id'] == inbox_id &&
      JrcBroker::MetaApiInbox.current_binding(message.inbox) == { integration_id: integration_id, url: url, binding_digest: binding_digest }
  end

  def current_binding?
    self.class.uncached do
      message.reload
      valid_receipt_context? && message.conversation.team_id == team_id && self.class.authorized_reply?(message) &&
        message.content_attributes.dig('jrc_broker_outbound', 'state') == 'PENDING' && !message.failed? &&
        JrcBroker::MetaApiInbox.window_open?(message.conversation)
    end
  end
end
