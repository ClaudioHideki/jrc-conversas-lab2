require 'active_support/core_ext/digest/uuid'

# Official lines use the account's existing encrypted control credential.
# Relay inboxes are explicitly provisioned, separate from the native callback.
class JrcBroker::MetaLine
  PROTOCOL = 'jrc-meta-line/1'.freeze
  ID = JrcBroker::HistoryImport::UUID
  DELIVERY = { 'SENT' => 'sent', 'DELIVERED' => 'delivered', 'READ' => 'read', 'FAILED' => 'failed' }.freeze

  def self.relay?(account, inbox)
    ENV.fetch('JRC_META_RELAY_BOXES', '').split(',').map(&:strip).include?("#{account}/#{inbox}")
  end

  def self.forward(message)
    raise JrcBroker::Client::Error, 'JRC_BROKER_DISABLED' unless JrcBroker::Configuration.enabled? && message.account.feature_enabled?('jrc_broker')

    client = JrcBroker::Context.new(account: message.account, user: message.sender, release_connection: true)
    new(client, message.inbox_id).reply(message)
  end

  def initialize(context, inbox_id)
    @context = context
    @account = context.account
    @inbox = @account.inboxes.where(channel_type: 'Channel::Api').find(inbox_id)
  end

  def status
    call(action: 'status')
  end

  def sync(after)
    granted = authorize_relay!
    page = call(action: 'incoming', after: after)
    rows = page.fetch('items')
    deny! unless rows.is_a?(Array) && rows.size <= 50
    cursor = after
    count = 0
    rows.each do |item|
      deny! unless item.fetch('cursor').to_i > cursor.to_i
      count += 1 if import(item, granted)
      cursor = item['cursor']
    end
    { imported: count, cursor: cursor, more: rows.size == 50 }
  end

  def reply(message)
    grant = authorize_relay!
    conversation = message.conversation
    verify_conversation!(conversation)
    deny! unless message.inbox_id == @inbox.id && message.account_id == @account.id && message.outgoing? && !message.private?
    deny! unless message.sender_type == 'User' && message.sender_id == @context.user.id && message.content_type == 'text'
    deny! unless message.attachments.empty? && message.content.present? && message.content_attributes.to_h['jrc_broker_message_id'].nil?
    deny! unless @account.users.exists?(message.sender_id) && @inbox.members.exists?(message.sender_id)
    remote = relay_identity!(conversation, grant)
    result = call(action: 'reply', conversation: remote, message: message.id, text: message.content)
    remember_receipt(message, result)
  end

  # A separate submission per delivery. Never edits, schedules or replays a campaign.
  def template(input)
    grant = status
    deny! unless grant['enabled'] == true && grant['guarded'] == false
    deny! unless grant.fetch('templates').include?([input.fetch('name'), input.fetch('language')].join(':'))
    conversation = @account.conversations.find_by!(inbox_id: @inbox.id, display_id: input.fetch('conversation'))
    verify_conversation!(conversation)
    consent!(conversation.contact)
    command = input.slice('campaign', 'delivery', 'name', 'language', 'variables').symbolize_keys
    if grant['mode'] == 'NATIVE'
      callback = "#{@context.integration.broker_origin}/v1/integrations/chatwoot/#{grant.fetch('integration')}/events"
      deny! unless @inbox.channel.secret.present? && @inbox.channel.webhook_url == callback
      command[:remoteConversation] = conversation.display_id
    else
      deny! unless grant['mode'] == 'RELAY'
      relay_box!
      command[:conversation] = relay_identity!(conversation, grant)
    end
    call(**command, action: 'template')
  end

  def receipt(identifier)
    deny! unless ID.match?(identifier.to_s)
    result = call(action: 'receipt', id: identifier)
    deny! unless result['id'] == identifier
    result
  end

  private

  def deny!
    raise JrcBroker::Client::Error.new('JRC_BROKER_META_LINE_UNAVAILABLE', status: 409)
  end

  def call(**command)
    result = @context.client.meta_line(@inbox.id, command)
    expected = [PROTOCOL, @account.id, @inbox.id, @context.integration.destination_revision]
    deny! unless result.is_a?(Hash) && result.values_at('protocol', 'account', 'inbox', 'revision') == expected
    result
  end

  def authorize_relay!
    grant = status
    deny! unless grant['mode'] == 'RELAY' && grant['enabled'] == true && grant['guarded'] == false && ID.match?(grant['integration'].to_s)
    relay_box!
    grant
  end

  def relay_box!
    deny! unless self.class.relay?(@account.id, @inbox.id)
    deny! unless @inbox.channel.webhook_url.blank? && !@inbox.greeting_enabled? && !@inbox.enable_auto_assignment?
    deny! if JrcBrokerInboxBinding.exists?(account_id: @account.id, inbox_id: @inbox.id)
    deny! if AgentBotInbox.exists?(account_id: @account.id, inbox_id: @inbox.id, status: :active)
  end

  def verify_conversation!(conversation)
    deny! unless conversation.account_id == @account.id && conversation.inbox_id == @inbox.id && !conversation.broker_standby?
    deny! if conversation.contact.blocked?
  end

  def consent!(contact)
    phone = JrcCampaigns::PhoneNormalizer.call(contact.phone_number)
    policy = JrcCampaigns::EligibilityPolicy.new(account: @account, contact: contact, phone_number: phone, purpose: 'whatsapp_campaigns')
    deny! if policy.rejection_reason
    deny! unless JrcCampaigns::Consent.active.exists?(account_id: @account.id, phone_number: phone, purpose: 'whatsapp_campaigns')
  end

  def relay_identity!(conversation, grant)
    attrs = conversation.additional_attributes
    remote = attrs['jrc_meta_conversation']
    deny! unless ID.match?(remote.to_s) && attrs['jrc_meta_line'] == grant['integration']
    identity = [@account.id, @inbox.id, @context.integration.organization_id, grant['integration'], remote].join(':')
    deny! unless conversation.uuid == Digest::UUID.uuid_v5(Digest::UUID::URL_NAMESPACE, identity)
    remote
  end

  def remember_receipt(message, result)
    deny! unless ID.match?(result['id'].to_s)
    message.with_lock do
      previous = message.additional_attributes.to_h['jrc_meta_receipt']
      deny! if previous && previous != result['id']
      attrs = message.additional_attributes.to_h.merge('jrc_meta_receipt' => result['id'])
      message.update_columns(additional_attributes: attrs, status: DELIVERY.fetch(result['state'], message.status)) # rubocop:disable Rails/SkipsModelValidations
    end
  end

  def import(item, grant)
    deny! unless ID.match?(item['id'].to_s) && item['text'].is_a?(String) && item['text'].length.between?(1, 4096)
    input = { 'organization_id' => @context.integration.organization_id, 'integration_id' => grant.fetch('integration'),
              'broker_contact_id' => item.fetch('contact'), 'broker_conversation_id' => item.fetch('conversation'),
              'phone' => item.fetch('phone'), 'name' => 'WhatsApp', 'occurred_at' => Integer(item.fetch('stamp')) }
    inserted = Message.transaction do
      @inbox.lock!
      relay_box!
      route = JrcBroker::HistoryBootstrap.new(@inbox, input).call
      thread = @account.conversations.lock.find_by!(inbox_id: @inbox.id, display_id: route.fetch(:conversation_id))
      verify_conversation!(thread)
      next nil if thread.messages.exists?(source_id: "broker-meta:#{item['id']}")

      persist(thread, item, input)
    end
    return false unless inserted

    notify_members(*inserted)
    true
  end

  def persist(thread, item, input)
    stamp = Time.at(input.fetch('occurred_at')).utc
    data = thread.additional_attributes.merge('jrc_meta_line' => input['integration_id'], 'jrc_meta_conversation' => item['conversation'])
    thread.update_columns(additional_attributes: data, last_activity_at: [thread.last_activity_at, stamp].compact.max,
                          status: Conversation.statuses.fetch('open')) # rubocop:disable Rails/SkipsModelValidations
    fields = { account_id: @account.id, inbox_id: @inbox.id, conversation_id: thread.id, source_id: "broker-meta:#{item['id']}",
               content: item['text'], processed_message_content: item['text'], content_type: Message.content_types.fetch('text'),
               message_type: Message.message_types.fetch('incoming'), status: Message.statuses.fetch('delivered'), private: false,
               sender_type: 'Contact', sender_id: thread.contact_id, content_attributes: { jrc_broker_message_id: item['id'] },
               additional_attributes: {}, created_at: stamp, updated_at: stamp }
    id = Message.insert_all!([fields], returning: %w[id]).rows.first.first # rubocop:disable Rails/SkipsModelValidations
    [thread, Message.find(id)]
  end

  def notify_members(thread, message)
    members = Conversations::EventVisibility.tokens(thread).compact.uniq
    members.each do |member|
      ActionCable.server.broadcast(member, { event: 'conversation.updated', data: thread.push_event_data.merge(account_id: @account.id) })
      ActionCable.server.broadcast(member, { event: 'message.updated', data: message.push_event_data.merge(account_id: @account.id) })
    end
  rescue StandardError => e
    Rails.logger.warn("JRC_META_PANEL_REFRESH_FAILED #{e.class.name}")
  end
end
