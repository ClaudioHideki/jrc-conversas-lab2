# frozen_string_literal: true

class JrcServiceDesk::ReplyIdentityService < JrcServiceDesk::BaseService
  def review(ticket_id:, inbox_id:)
    @context = fresh_context!
    ticket = JrcServiceDesk::TicketPolicy::Scope.new(context.to_h, JrcServiceDesk::Ticket).resolve.find(ticket_id)
    authorize!(ticket, :manage_reply_identity?)
    inbox = authorized_inbox(inbox_id, available: false)
    identity = active_for(ticket, inbox).first
    channel = JrcServiceDesk::ConversationReplyService.channel(inbox)
    return { channel: identity&.channel, shared: false, identity: summary(identity, ticket), candidates: [] } unless channel

    field = JrcServiceDesk::RequesterContactDetails.address_field(channel)
    address = JrcServiceDesk::RequesterContactDetails.call(ticket.requester).fetch(field)
    { channel: channel, shared: address.present? && JrcServiceDesk::RequesterContactDetails.shared_address?(ticket.requester, channel, address),
      company: visible_company_name(ticket.company_id), establishment: visible_company_name(ticket.establishment_company_id),
      identity: summary(identity, ticket), candidates: candidates(ticket, inbox, channel, address) }
  end

  def inboxes(ticket)
    @context = fresh_context!
    authorize!(ticket, :manage_reply_identity?)
    configured = JrcServiceDesk::ReplyIdentity.active.where(account_id: ticket.account_id, unit_id: ticket.unit_id, ticket_id: ticket.id)
                                              .pluck(:inbox_id, :channel).to_h
    inbox_scope.includes(:channel).filter_map do |inbox|
      channel = JrcServiceDesk::ConversationReplyService.channel(inbox) || configured[inbox.id]
      { id: inbox.id.to_s, name: inbox.name, channel: channel } if channel
    end
  end

  def confirm(ticket_id:, inbox_id:, recipient_id:, reason:, conversation_id: nil, origin: 'service_desk', dry_run: false)
    reason = checked_reason(reason)
    if dry_run
      @context = fresh_context!
      preview_ticket = JrcServiceDesk::TicketPolicy::Scope.new(context.to_h, JrcServiceDesk::Ticket).resolve.find(ticket_id)
      authorize!(preview_ticket, :manage_reply_identity?)
      inbox, recipient, conversation, proof = proposed(preview_ticket, inbox_id, recipient_id, conversation_id)
      current = active_for(preview_ticket, inbox).first
      fail_with('reply_identity_revoke_first') if current && current.fingerprint != proof[:fingerprint]
      return { before: summary(current, preview_ticket), proposed: proof.slice(:channel, :scope_snapshot),
               recipient_id: recipient.id.to_s, conversation_id: conversation&.id&.to_s }
    end

    with_ticket(ticket_id, :manage_reply_identity?) do |ticket|
      inbox, recipient, conversation, proof = proposed(ticket, inbox_id, recipient_id, conversation_id, lock: true)
      current = active_for(ticket, inbox).lock.first
      next summary(current, ticket) if current&.fingerprint == proof[:fingerprint]

      fail_with('reply_identity_revoke_first') if current
      record = JrcServiceDesk::ReplyIdentity.create!(account: context.account, unit: ticket.unit, ticket: ticket,
                                                      requester: ticket.requester, recipient: recipient, inbox: inbox,
                                                      conversation: conversation, confirmed_by_membership: actor_membership,
                                                      reason: reason, origin: origin, **proof)
      append_event!(ticket, 'reply_identity_confirmed', audit_data(record))
      summary(record, ticket)
    end
  end

  def revoke(ticket_id:, inbox_id:, identity_id:, reason:, dry_run: false)
    if dry_run
      result = review(ticket_id: ticket_id, inbox_id: inbox_id)
      fail_with('reply_identity_changed') unless result.dig(:identity, :id) == identity_id.to_s

      checked_reason(reason)
      return result.fetch(:identity)
    end

    with_ticket(ticket_id, :manage_reply_identity?) do |ticket|
      inbox = authorized_inbox(inbox_id, available: false)
      record = scoped(ticket, inbox).lock.find(JrcServiceDesk::Input.id(identity_id))
      next summary(record, ticket) if record.revoked_at

      record.update!(revoked_at: Time.current, revoked_by_membership: actor_membership, revocation_reason: checked_reason(reason))
      append_event!(ticket, 'reply_identity_revoked', audit_data(record))
      summary(record, ticket)
    end
  end

  private

  def checked_reason(value)
    reason = text(value).strip
    raise ArgumentError, 'Invalid confirmation reason' unless reason.length.between?(3, 500)

    reason
  end

  def authorized_inbox(id, available: true)
    inbox = inbox_scope.find(JrcServiceDesk::Input.id(id))
    fail_with('reply_channel_unavailable') if available && !JrcServiceDesk::ConversationReplyService.channel(inbox)

    inbox
  end

  def inbox_scope
    JrcServiceDesk::NativeExecutionContext.with(context.to_h) { context.user.assigned_inboxes.where(account_id: context.account.id) }
  end

  def visible_company_name(id)
    return unless id

    JrcCrm::CorporateCoverage.new(account: context.account, user: context.user)
                            .companies(context.account.master_companies).where(id: id).pick(:name)
  end

  def proposed(ticket, inbox_id, recipient_id, conversation_id, lock: false)
    inbox = authorized_inbox(inbox_id)
    recipient_id = JrcServiceDesk::Input.id(recipient_id)
    fail_with('reply_identity_unconfirmed') if recipient_id == ticket.requester_id
    JrcServiceDesk::ReplyIdentity.lock_contacts(ticket, recipient_id) if lock
    recipient = JrcServiceDesk::RequesterDirectory.new(context).visible_contacts.find(recipient_id)
    conversation = recipient.conversations.where(account_id: ticket.account_id, inbox_id: inbox.id)
                            .find(JrcServiceDesk::Input.id(conversation_id)) if conversation_id
    proof = route(ticket, recipient, inbox, conversation).proof
    fail_with('reply_identity_unconfirmed') unless proof

    [inbox, recipient, conversation, proof]
  end

  def candidates(ticket, inbox, channel, address)
    return [] if address.blank?

    lookup = channel == 'email' ? { email: address } : { phone: address }
    ids = JrcCustomers::IdentityResolver.new(account: context.account).call(**lookup, exclude_id: ticket.requester_id, country: 'BR').ids
    directory = JrcServiceDesk::RequesterDirectory.new(context)
    groups = JrcBroker::GroupContactAccess.new(account: context.account, user: context.user)
    groups.excluding_groups(directory.visible_contacts).where(id: ids).includes(:company).order(:id).filter_map do |contact|
      next unless Pundit.policy!(context.to_h, contact).show?

      rows = contact.conversations.where(account_id: ticket.account_id, inbox_id: inbox.id).includes(:contact_inbox).order(:id).limit(25)
      proven = rows.select { |conversation| route(ticket, contact, inbox, conversation).proof }
      { id: contact.id.to_s, name: contact.name, company: contact.company&.name,
        kind: JrcCustomers::RequesterIdentity.reason(contact) || 'person',
        conversations: proven.map { |conversation| { id: conversation.id.to_s, number: conversation.display_id.to_s } },
        can_create: channel == 'email' && route(ticket, contact, inbox, nil).proof.present? }
    end
  end

  def route(ticket, contact, inbox, conversation)
    JrcServiceDesk::ReplyIdentityRoute.new(ticket: ticket, contact: contact, inbox: inbox, conversation: conversation, context: context)
  end

  def scoped(ticket, inbox)
    JrcServiceDesk::ReplyIdentity.where(account_id: ticket.account_id, unit_id: ticket.unit_id, ticket_id: ticket.id, inbox_id: inbox.id)
  end

  def active_for(ticket, inbox)
    scoped(ticket, inbox).active
  end

  def summary(record, ticket)
    return unless record

    status = if record.revoked_at
               'revoked'
             elsif JrcServiceDesk::ReplyIdentityRoute.current?(record, ticket, context)
               'confirmed'
             else
               'review_required'
             end
    { id: record.id.to_s, status: status, recipient_id: record.recipient_id.to_s, conversation_id: record.conversation_id&.to_s,
      confirmed_at: record.created_at.iso8601, channel: record.channel }
  end

  def audit_data(record)
    { 'identity_id' => record.id, 'recipient_id' => record.recipient_id, 'inbox_id' => record.inbox_id, 'channel' => record.channel,
      'conversation_id' => record.conversation_id, 'origin' => record.origin }
  end

  def fail_with(code)
    raise JrcServiceDesk::RequestValidationError, code
  end
end
