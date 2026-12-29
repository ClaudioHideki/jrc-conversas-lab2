class JrcBroker::MetaApiInbox
  WINDOW_SECONDS = 86_400
  ID = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/

  def self.selected?(inbox)
    scope = ENV['JRC_META_API_INBOX']
    scope && inbox && scope == "#{inbox.account_id}/#{inbox.id}" && inbox.channel_type == 'Channel::Api'
  end

  def self.enabled?(inbox)
    return false unless selected?(inbox)

    channel = inbox.channel
    url = ENV['JRC_META_API_WEBHOOK_URL']
    url.to_s.start_with?('https://') && channel.webhook_url == url && !channel.secret.to_s.strip.empty?
  end

  def self.delivery_binding(inbox, integration)
    return unless integration && enabled?(inbox) && integration.account_id == inbox.account_id

    scope = ENV['JRC_META_API_CLOCK_SCOPE'].to_s
    org, channel, link = scope.split('/')
    return unless [org, channel, link].all? { |key| ID.match?(key.to_s) }
    return unless scope == [integration.organization_id, channel, link, inbox.account_id, inbox.id].join('/')

    revision = ENV['JRC_META_API_DESTINATION_REVISION']
    ingress = ENV['JRC_META_API_INGRESS_TOKEN_ID']
    return unless /\A[1-9]\d*\z/.match?(ingress.to_s) && revision == integration.destination_revision.to_s

    url = "#{integration.broker_origin}/v1/integrations/chatwoot/#{link}/events"
    return unless inbox.channel.webhook_url == url

    digest = Digest::SHA256.hexdigest([scope, url, revision, ingress, inbox.channel.secret].join("\0"))
    { integration_id: link, url: url, binding_digest: digest }
  end

  def self.current_binding(inbox)
    return unless selected?(inbox) && JrcBroker::Configuration.enabled?
    return if JrcBrokerInboxBinding.exists?(account_id: inbox.account_id, inbox_id: inbox.id)

    integration = JrcBrokerIntegration.find_by(account_id: inbox.account_id)
    return unless integration

    JrcBroker::Configuration.allowed_origin!(integration.broker_origin)
    delivery_binding(inbox, integration)
  rescue JrcBroker::Configuration::InvalidConfiguration
    nil
  end

  def self.self_assignment?(conversation, actor_id, requested_id, api_token)
    !api_token && actor_id && requested_id.to_s == actor_id.to_s && enabled?(conversation.inbox)
  end

  def self.eligible?(conversation, actor_id)
    inbox = conversation.inbox
    team = conversation.team
    enabled?(inbox) && conversation.open? && !standby?(conversation) && conversation.assignee_agent_bot_id.nil? &&
      inbox.account_id == conversation.account_id && inbox.id == conversation.inbox_id &&
      team && team.account_id == inbox.account_id && team.id == conversation.team_id &&
      inbox.members.exists?(id: actor_id) && team.members.exists?(id: actor_id)
  end

  def self.standby?(conversation)
    !conversation.additional_attributes.to_h['jrc_standby_integration'].to_s.empty?
  end

  def self.payload(conversation, actor_id, accepted_at, delivery_id)
    { event: 'jrc_human_accepted', version: 1, account: { id: conversation.account_id }, inbox: { id: conversation.inbox_id },
      conversation: { id: conversation.display_id, inbox_id: conversation.inbox_id },
      team_id: conversation.team_id, agent_id: actor_id, accepted_at: accepted_at, delivery_id: delivery_id }
  end

  def self.open_at?(timestamp, now)
    timestamp.is_a?(Integer) && timestamp.positive? && timestamp <= now && timestamp > now - WINDOW_SECONDS
  end

  def self.window_open?(conversation)
    return false unless enabled?(conversation.inbox) && !standby?(conversation)

    # Use the latest verified provider clock. A retry or an imported history row
    # may be persisted much later and cannot extend the free-form service window.
    now = Time.current.to_i
    timestamp = conversation.messages.incoming.where(account_id: conversation.account_id, inbox_id: conversation.inbox_id, private: false)
                            .where("content_attributes->>'jrc_meta_clock_version' = '1'")
                            .where("content_attributes->>'jrc_meta_received_at' ~ '^[1-9][0-9]{0,11}$'")
                            .where("COALESCE(content_attributes->>'jrc_broker_historical', 'false') = 'false'")
                            .maximum(Arel.sql("(content_attributes->>'jrc_meta_received_at')::bigint"))
    open_at?(timestamp, now)
  end

  def self.validate_message(message)
    return unless message.inbox && selected?(message.inbox)

    attrs = message.content_attributes.to_h
    trusted = message.jrc_meta_token_id && ENV['JRC_META_API_INGRESS_TOKEN_ID'] == message.jrc_meta_token_id.to_s &&
              enabled?(message.inbox) && attrs['jrc_broker_message_id'].present?
    if message.incoming?
      return unless attrs.key?('jrc_meta_clock_version') || attrs.key?('jrc_meta_received_at')
      return if trusted && attrs['jrc_meta_clock_version'] == 1 && attrs['jrc_meta_received_at'].is_a?(Integer)

      message.errors.add(:base, 'JRC_META_CLOCK_UNAUTHORIZED')
    elsif message.outgoing? && !message.private? && !trusted
      message.errors.add(:base, 'CUSTOMER_SERVICE_WINDOW_CLOSED') unless window_open?(message.conversation)
      return if JrcBrokerMetaDelivery.authorized_reply?(message) && current_binding(message.inbox) && attrs['jrc_broker_outbound'].nil?

      message.errors.add(:base, 'JRC_META_REPLY_NOT_AUTHORIZED')
    end
  end
end
