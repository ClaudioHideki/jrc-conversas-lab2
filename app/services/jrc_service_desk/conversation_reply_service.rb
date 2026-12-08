# frozen_string_literal: true

class JrcServiceDesk::ConversationReplyService < JrcServiceDesk::BaseService
  def self.channel(inbox)
    channel = JrcServiceDesk::NotificationEngine.channel(inbox)
    return channel if channel
    return unless Messages::DirectWaidRetryGuard.configured?(inbox)
    return if JrcBrokerInboxBinding.exists?(account_id: inbox.account_id, inbox_id: inbox.id)

    'whatsapp'
  end

  def call(ticket_id:, inbox:, contact:, params:)
    with_ticket(identifier!(ticket_id), :view_conversations?) do |ticket|
      validate_destination!(ticket, inbox, contact)
      channel = self.class.channel(inbox)
      raise JrcServiceDesk::ConversationReplyError, 'reply_channel_unavailable' unless channel

      identity = JrcServiceDesk::ReplyIdentityRoute.active_for(ticket, inbox.id)
      recipient = identity ? confirmed_recipient!(identity, ticket, channel) : prepare_recipient!(contact, channel)
      message = reply_message(params)
      conversation = if identity
                       confirmed_conversation(ticket, identity, recipient, inbox, params)
                     else
                       reply_conversation(ticket, recipient, inbox, channel, params)
                     end
      authorize!(conversation, :show?)
      # The native inbox webhook needs the public number assigned by PostgreSQL.
      conversation.reload if conversation.display_id.nil?
      send_reply(ticket, conversation, message, identity) if message
      conversation
    end
  end

  private

  def confirmed_recipient!(identity, ticket, channel)
    JrcServiceDesk::ReplyIdentity.lock_contacts(ticket, identity.recipient_id)
    recipient = identity.recipient
    raise JrcServiceDesk::ConversationReplyError, 'reply_identity_unconfirmed' unless recipient

    unless identity.channel == channel && JrcServiceDesk::ReplyIdentityRoute.current?(identity, ticket, context)
      raise JrcServiceDesk::ConversationReplyError, 'reply_identity_unconfirmed'
    end

    recipient
  end

  def confirmed_conversation(ticket, identity, contact, inbox, params)
    explicit = params[:service_desk_conversation_id]
    conversation = identity.conversation
    if explicit.present?
      linked = linked_conversation(ticket, inbox, contact, explicit)
      raise JrcServiceDesk::ConversationReplyError, 'reply_identity_unconfirmed' if conversation && linked != conversation

      conversation ||= linked
    end
    conversation ||= contact.conversations.where(account_id: ticket.account_id, inbox_id: inbox.id).order(last_activity_at: :desc, id: :desc)
                            .find { |row| JrcServiceDesk::ReplyIdentityRoute.permits?(identity, ticket, row, context) }
    unless conversation
      authorize!(ticket, :link_conversation?)
      # A confirmed email route must never move an existing ContactInbox to another contact.
      binding = inbox.contact_inboxes.create_or_find_by!(source_id: contact.email) { |row| row.contact = contact }
      raise JrcServiceDesk::ConversationReplyError, 'reply_identity_unconfirmed' if binding.contact_id != contact.id

      conversation = build_conversation(contact, inbox, params, binding: binding)
    end
    unless JrcServiceDesk::ReplyIdentityRoute.permits?(identity, ticket, conversation, context)
      raise JrcServiceDesk::ConversationReplyError, 'reply_identity_unconfirmed'
    end

    unless ticket.ticket_conversations.exists?(conversation_id: conversation.id)
      JrcServiceDesk::LinkConversationService.new(user_context: context.to_h).call(ticket_id: ticket.id, conversation_id: conversation.id)
    end
    conversation
  end

  def reply_conversation(ticket, contact, inbox, channel, params)
    linked = linked_conversation(ticket, inbox, contact, params[:service_desk_conversation_id])
    broker_whatsapp = channel == 'whatsapp' && inbox.api?
    mapped = mapped_whatsapp_conversation(contact, inbox) if broker_whatsapp
    return linked if linked && (linked == mapped || (!mapped && !historical_whatsapp_route?(linked, broker_whatsapp)))

    authorize!(ticket, :link_conversation?)
    conversation = mapped
    conversation ||= existing_whatsapp_conversation(contact, inbox) if channel == 'whatsapp'
    conversation ||= build_conversation(contact, inbox, params)
    if !mapped && historical_whatsapp_route?(conversation, broker_whatsapp)
      raise JrcServiceDesk::ConversationReplyError, 'reply_conversation_unconfirmed'
    end

    JrcServiceDesk::LinkConversationService.new(user_context: context.to_h).call(ticket_id: ticket.id, conversation_id: conversation.id)
    conversation
  end

  def reply_message(params)
    return if params[:service_desk_open].to_s == 'true'

    params.permit(message: [:content, :cc_emails, :bcc_emails, { attachments: [], template_params: {} }]).require(:message)
  end

  def send_reply(ticket, conversation, message, identity)
    ensure_reply_allowed!(conversation, message)
    uploads = message[:attachments] || []
    JrcServiceDesk::InteractionAttachments.prepare(uploads) if uploads.present?
    if conversation.inbox.email? && uploads.sum(&:size) > 20.megabytes
      raise ActionController::ParameterMissing, 'total email attachment size exceeds 20 MB'
    end

    Messages::MessageBuilder.new(context.user, conversation, message).perform do |reply|
      reply.content_attributes['service_desk_ticket_id'] = ticket.id.to_s
      reply.content_attributes['service_desk_reply_identity_id'] = identity.id.to_s if identity
    end
  rescue ArgumentError => e
    raise ActionController::ParameterMissing, e.message
  end

  def identifier!(value)
    JrcServiceDesk::Input.id(value)
  rescue ArgumentError
    raise ActiveRecord::RecordNotFound
  end

  def build_conversation(contact, inbox, params, binding: nil)
    attributes = params.permit(additional_attributes: [:mail_subject])
    attributes[:assignee_id] = context.user.id
    ConversationBuilder.new(params: attributes, contact_inbox: binding || contact_inbox(contact, inbox)).perform
  end

  def validate_destination!(ticket, inbox, contact)
    return if inbox&.account_id == ticket.account_id && contact&.id == ticket.requester_id && contact.account_id == ticket.account_id

    raise Pundit::NotAuthorizedError
  end

  def prepare_recipient!(contact, channel)
    field = JrcServiceDesk::RequesterContactDetails.address_field(channel)
    contact.with_lock do
      details = JrcServiceDesk::RequesterContactDetails.call(contact)
      address = details.fetch(field)
      raise JrcServiceDesk::ConversationReplyError, 'reply_recipient_missing' if address.blank?
      if JrcServiceDesk::RequesterContactDetails.shared_address?(contact, channel, address)
        raise JrcServiceDesk::ConversationReplyError, 'reply_recipient_ambiguous'
      end
      groups = JrcBroker::GroupContactAccess.new(account: context.account, user: context.user)
      raise JrcServiceDesk::ConversationReplyError, 'reply_identity_unconfirmed' if groups.group?(contact)
      next contact if contact[field].present?

      # Native channels read the contact again when the queued reply is sent.
      authorize!(contact, :update?)
      contact.update!(field => address)
      contact
    end
  end

  def contact_inbox(contact, inbox)
    return ContactInboxBuilder.new(contact: contact, inbox: inbox, source_id: nil).perform unless inbox.api?

    inbox.contact_inboxes.where(contact: contact).last ||
      ContactInboxBuilder.new(contact: contact, inbox: inbox, source_id: nil).perform
  end

  def mapped_whatsapp_conversation(contact, inbox)
    phone = JrcCustomers::Identity.phone(contact.phone_number, country: 'BR')
    return unless phone

    jid = "#{phone.delete_prefix('+')}@s.whatsapp.net"
    mapped_ids = JrcBrokerHistoryReceipt.current_chats(context.account).where(inbox_id: inbox.id, contact_id: contact.id)
                                       .where("recipient->>'kind' = 'INDIVIDUAL' AND recipient->>'jid' = ?", jid)
                                       .distinct.limit(2).pluck(:conversation_id)
    return if mapped_ids.empty?
    raise JrcServiceDesk::ConversationReplyError, 'reply_conversation_unconfirmed' unless mapped_ids.one?

    contact.conversations.where(account_id: context.account.id, inbox_id: inbox.id).find(mapped_ids.first)
  end

  def historical_whatsapp_route?(conversation, broker_whatsapp)
    return false unless broker_whatsapp

    conversation.additional_attributes.to_h['jrc_broker_historical'].to_s == 'true' ||
      historical_whatsapp_routes(conversation.inbox).exists?(conversation_id: conversation.id)
  end

  def historical_whatsapp_routes(inbox)
    JrcBrokerHistoryReceipt.where(account_id: context.account.id, inbox_id: inbox.id, record_kind: 'CHAT')
  end

  def existing_whatsapp_conversation(contact, inbox)
    scope = contact.conversations.where(account_id: context.account.id, inbox_id: inbox.id).order(last_activity_at: :desc, id: :desc)
    if inbox.api?
      scope = scope.where.not(id: historical_whatsapp_routes(inbox).select(:conversation_id))
                   .where("conversations.additional_attributes->>'jrc_broker_historical' IS DISTINCT FROM 'true'")
    end

    active = scope.where.not(status: :resolved).find do |conversation|
      Pundit.policy!(context.to_h, conversation).show?
    end
    return active if active

    incoming = Message.incoming.where(account_id: context.account.id, inbox_id: inbox.id).select(:conversation_id)
    scope.resolved.where(id: incoming).find { |conversation| Pundit.policy!(context.to_h, conversation).show? }
  end

  def linked_conversation(ticket, inbox, recipient, explicit_id)
    links = ticket.ticket_conversations.joins(:conversation).includes(:conversation)
                  .where(conversations: { account_id: ticket.account_id, contact_id: recipient.id, inbox_id: inbox.id })
    if explicit_id.present?
      requested = links.find_by!(conversation_id: identifier!(explicit_id))
      authorize!(requested, :show?)
      return requested.conversation
    end

    links.order(id: :desc).find do |link|
      JrcServiceDesk::TicketConversationPolicy.new(context.to_h, link).show?
    end&.conversation
  end

  def ensure_reply_allowed!(conversation, message)
    return if conversation.can_reply? || message[:template_params].present?

    raise JrcServiceDesk::ConversationReplyError, 'reply_window_closed'
  end
end
