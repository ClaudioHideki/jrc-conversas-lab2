# frozen_string_literal: true

class Api::V1::Accounts::JrcServiceDesk::ReplyIdentitiesController < Api::V1::Accounts::JrcServiceDesk::OperationsController
  before_action :authorize_identity_management!

  def show
    values = ::JrcServiceDesk::Input.attributes(query_values, %w[inbox_id])
    result = if values['inbox_id']
               service.review(ticket_id: strict_ticket.id, inbox_id: values['inbox_id'])
             else
               { inboxes: service.inboxes(strict_ticket) }
             end
    render json: base_payload.merge(ticket_id: strict_ticket.id.to_s, **result)
  end

  def create
    values = body_values(%w[inbox_id recipient_id conversation_id reason])
    result = service.confirm(ticket_id: strict_ticket.id, **values.symbolize_keys)
    render json: base_payload.merge(ticket_id: strict_ticket.id.to_s, identity: result)
  end

  def destroy
    values = body_values(%w[inbox_id identity_id reason])
    result = service.revoke(ticket_id: strict_ticket.id, **values.symbolize_keys)
    render json: base_payload.merge(ticket_id: strict_ticket.id.to_s, identity: result)
  end

  private

  def authorize_identity_management!
    authorize strict_ticket, :manage_reply_identity?
  end

  def service
    @service ||= ::JrcServiceDesk::ReplyIdentityService.new(user_context: pundit_user)
  end
end
