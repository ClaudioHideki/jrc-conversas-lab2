# frozen_string_literal: true

class JrcServiceDesk::ReplyIdentityDelivery
  def self.authorize!(message)
    attributes = message.content_attributes.to_h
    return unless attributes['service_desk_reply_identity_id']

    member = message.account.account_users.find_by(user_id: message.sender_id) if message.sender_type == 'User'
    identity = JrcServiceDesk::ReplyIdentity.active.find_by(id: attributes['service_desk_reply_identity_id'],
                                                            account_id: message.account_id, ticket_id: attributes['service_desk_ticket_id'])
    if member && identity && message.outgoing? && !message.private?
      context = JrcServiceDesk::OperationalContext.new(account: message.account, user: member.user, account_user: member)
      ticket = identity.ticket
      policy = JrcServiceDesk::TicketPolicy.new(context.to_h, ticket)
      return if policy.view_conversations? && ticket.ticket_conversations.exists?(conversation_id: message.conversation_id) &&
                JrcServiceDesk::ReplyIdentityRoute.permits?(identity, ticket, message.conversation, context)
    end
    raise Pundit::NotAuthorizedError, 'Destinatário do Service Desk precisa de nova confirmação.'
  end
end
