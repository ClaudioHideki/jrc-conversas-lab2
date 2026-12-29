class JrcBroker::HumanAcceptanceJob < ApplicationJob
  queue_as :medium
  self.log_arguments = false
  retry_on StandardError, wait: :polynomially_longer, attempts: 6

  def perform(account_id, inbox_id, conversation_id, team_id, agent_id, accepted_at, delivery_id, binding_digest)
    conversation = Conversation.find_by(id: conversation_id, account_id: account_id, inbox_id: inbox_id, team_id: team_id, assignee_id: agent_id)
    return unless conversation && JrcBroker::MetaApiInbox.eligible?(conversation, agent_id)
    return unless binding_digest && JrcBroker::MetaApiInbox.current_binding(conversation.inbox)&.fetch(:binding_digest) == binding_digest

    channel = conversation.inbox.channel
    payload = JrcBroker::MetaApiInbox.payload(conversation, agent_id, accepted_at, delivery_id)
    Webhooks::Trigger.execute(channel.webhook_url, payload, :api_inbox_webhook, secret: channel.secret, delivery_id: delivery_id, strict: true)
  end
end
