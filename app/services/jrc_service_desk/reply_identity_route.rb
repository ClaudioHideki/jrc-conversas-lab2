# frozen_string_literal: true

class JrcServiceDesk::ReplyIdentityRoute
  def initialize(ticket:, contact:, inbox:, conversation:, context:)
    @ticket = ticket
    @contact = contact
    @inbox = inbox
    @conversation = conversation
    @context = context
  end

  def proof
    return unless @contact && @inbox && @ticket.requester && scopes_match?
    return unless allowed_contact?(@ticket.requester) && allowed_contact?(@contact)
    return unless allowed_inbox?
    return if @contact.blocked? || @ticket.requester.blocked?

    channel = JrcServiceDesk::ConversationReplyService.channel(@inbox)
    return unless channel

    field = JrcServiceDesk::RequesterContactDetails.address_field(channel)
    target = normalize(channel, @contact[field])
    source = normalize(channel, JrcServiceDesk::RequesterContactDetails.call(@ticket.requester).fetch(field))
    return unless target && target == source

    return unless @conversation ? valid_conversation? : channel == 'email'

    route = channel == 'email' ? email_route(target) : whatsapp_route(target)
    return unless route

    snapshot = {
      'company_id' => @ticket.company_id, 'establishment_id' => @ticket.establishment_company_id,
      'requester_company_id' => @ticket.requester.company_id, 'recipient_company_id' => @contact.company_id
    }
    fingerprint = JrcServiceDesk::CanonicalJson.digest([@ticket.id, @ticket.requester_id, @contact.id, @inbox.id,
                                                         @conversation&.id, channel, target, snapshot, route,
                                                         @inbox.channel.updated_at.iso8601(6)])
    { channel: channel, address: target, scope_snapshot: snapshot, fingerprint: fingerprint }
  end

  def self.current?(identity, ticket, context)
    return false unless identity && identity.revoked_at.nil? && identity.requester_id == ticket.requester_id

    value = new(ticket: ticket, contact: identity.recipient, inbox: identity.inbox,
                conversation: identity.conversation, context: context).proof
    value && value[:fingerprint] == identity.fingerprint
  end

  def self.active_for(ticket, inbox_id)
    JrcServiceDesk::ReplyIdentity.active.find_by(account_id: ticket.account_id, unit_id: ticket.unit_id, ticket_id: ticket.id, inbox_id: inbox_id)
  end

  def self.permits?(identity, ticket, conversation, context)
    return false unless identity && conversation.contact_id == identity.recipient_id && conversation.inbox_id == identity.inbox_id
    return false unless current?(identity, ticket, context)
    return conversation.id == identity.conversation_id if identity.conversation_id

    new(ticket: ticket, contact: conversation.contact, inbox: conversation.inbox, conversation: conversation, context: context).proof.present?
  end

  private

  def allowed_contact?(contact)
    directory = JrcServiceDesk::RequesterDirectory.new(@context)
    return false if JrcCustomers::RequesterIdentity.reason(contact)
    return false if JrcBroker::GroupContactAccess.new(account: @context.account, user: @context.user).group?(contact)

    directory.visible_contacts.exists?(id: contact.id) && Pundit.policy!(@context.to_h, contact).show?
  end

  def allowed_inbox?
    JrcServiceDesk::NativeExecutionContext.with(@context.to_h) { Pundit.policy!(@context.to_h, @inbox).show? }
  end

  def scopes_match?
    return false unless [@ticket, @inbox, @ticket.requester, @contact].all? { |row| row.account_id == @context.account.id }
    return false unless @context.unit_allowed?(@ticket.unit)
    return false unless allowed_company_ids.all? { |id| visible_companies.exists?(id: id) }

    @contact.company_id.nil? || allowed_company_ids.include?(@contact.company_id)
  end

  def allowed_company_ids
    [@ticket.company_id, @ticket.establishment_company_id, @ticket.requester.company_id].compact.uniq
  end

  def visible_companies
    JrcCrm::CorporateCoverage.new(account: @context.account, user: @context.user).companies(@context.account.master_companies)
  end

  def valid_conversation?
    @conversation.account_id == @ticket.account_id && @conversation.inbox_id == @inbox.id &&
      @conversation.contact_id == @contact.id && @conversation.contact_inbox&.contact_id == @contact.id &&
      @conversation.contact_inbox.inbox_id == @inbox.id &&
      JrcServiceDesk::NativeExecutionContext.with(@context.to_h) { Pundit.policy!(@context.to_h, @conversation).show? }
  end

  def normalize(channel, address)
    channel == 'email' ? JrcCustomers::Identity.email(address) : JrcCustomers::Identity.phone(address, country: 'BR')
  end

  def email_route(address)
    if @conversation
      return unless normalize('email', @conversation.contact_inbox.source_id) == address
    else
      return if @inbox.contact_inboxes.where.not(contact_id: @contact.id).exists?(source_id: @contact.email)
    end
    ['email', @conversation&.contact_inbox_id]
  end

  def whatsapp_route(address)
    digits = address.delete_prefix('+')
    jid = "#{digits}@s.whatsapp.net"
    source = @conversation.contact_inbox.source_id
    return if source.end_with?('@g.us')
    return if @contact.identifier.to_s.end_with?('@g.us')

    if @inbox.api?
      return api_route(jid, source)
    end

    expected = @inbox.twilio? ? "whatsapp:#{address}" : digits
    [@inbox.channel_type, source] if source == expected
  end

  def api_route(jid, source)
    if (configuration = JrcBroker::OutboundChannel.configuration(@inbox))
      chats = JrcBrokerHistoryReceipt.current_chats(@context.account).where(inbox_id: @inbox.id, contact_id: @contact.id)
                                     .where("recipient->>'kind' = 'INDIVIDUAL' AND recipient->>'jid' = ?", jid)
                                     .distinct.limit(2).pluck(:conversation_id)
      return ['broker', configuration, jid, source] if chats == [@conversation.id]

      return
    end

    return unless Messages::DirectWaidRetryGuard.configured?(@inbox)
    return if JrcBrokerInboxBinding.exists?(account_id: @inbox.account_id, inbox_id: @inbox.id)
    return if @conversation.additional_attributes.to_h['jrc_broker_historical'].to_s == 'true'
    return if JrcBrokerHistoryReceipt.exists?(account_id: @inbox.account_id, conversation_id: @conversation.id, record_kind: 'CHAT')
    return if source.include?('@') && source != jid
    return unless source == jid || @contact.identifier == jid

    ['direct', jid, source]
  end
end
