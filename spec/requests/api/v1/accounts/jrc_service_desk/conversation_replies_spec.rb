# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Service Desk replies from the ticket', type: :request do
  include_context 'JRC Service Desk domain'

  let(:ticket) { sd_ticket }
  let(:headers) { sd_user.create_new_auth_token }
  let(:email_inbox) { create(:channel_email, account: sd_account).inbox }
  let(:whatsapp_inbox) { create(:channel_whatsapp, account: sd_account, validate_provider_config: false, sync_templates: false).inbox }
  let(:path) { "/api/v1/accounts/#{sd_account.id}/conversations" }
  let(:detail_path) { "/api/v1/accounts/#{sd_account.id}/jrc_service_desk/tickets/#{ticket.id}" }
  let(:linked_operator_role) do
    permissions = %w[conversation_manage jrc_service_desk_module_view jrc_service_desk_tickets_view jrc_service_desk_conversations_view]
    create(:custom_role, account: sd_account, permissions: permissions)
  end

  before do
    sd_contact.update!(email: 'requester@example.test', phone_number: '+5511999991001')
  end

  def send_reply(inbox, attributes = {})
    post path, headers: headers, as: :json, params: {
      contact_id: sd_contact.id, inbox_id: inbox.id, service_desk_ticket_id: ticket.id,
      message: { content: 'Reply from this ticket' }, additional_attributes: { mail_subject: 'Ticket update' }
    }.merge(attributes)
  end

  it 'creates and links a native email thread for the ticket requester' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    expect { send_reply(email_inbox) }.to change { ticket.ticket_conversations.count }.by(1)
    expect(response).to have_http_status(:ok)
    conversation = ticket.ticket_conversations.last.conversation
    expect(conversation.contact).to eq(sd_contact)
    expect(conversation.additional_attributes['mail_subject']).to eq('Ticket update')
    expect(conversation.messages.outgoing.last).to have_attributes(content: 'Reply from this ticket', sender: sd_user)
  end

  it 'opens email with the requester and ticket subject, leaving delivery to the native reply action' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    send_reply(email_inbox, service_desk_open: true, message: nil)
    expect(response).to have_http_status(:ok)
    conversation = ticket.ticket_conversations.last.conversation
    expect(conversation).to have_attributes(contact: sd_contact, inbox: email_inbox)
    expect(conversation.additional_attributes['mail_subject']).to eq('Ticket update')
    expect(conversation.messages.outgoing).to be_empty

    post "#{path}/#{conversation.display_id}/messages", headers: headers, params: { content: 'Native email reply' }, as: :json
    expect(response).to have_http_status(:ok)
    expect(conversation.messages.outgoing.last.content).to eq('Native email reply')
  end

  it 'opens and links an existing WhatsApp conversation without sending anything or requiring an open reply window' do
    create(:inbox_member, inbox: whatsapp_inbox, user: sd_user)
    existing = create(:conversation, inbox: whatsapp_inbox, account: sd_account, contact: sd_contact)
    expect { send_reply(whatsapp_inbox, service_desk_open: true) }.not_to change(Conversation, :count)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['id']).to eq(existing.display_id)
    expect(ticket.ticket_conversations.last.conversation).to eq(existing)
    expect(existing.messages.outgoing).to be_empty
  end

  it 'reuses the same email thread and exposes the sent message in the ticket history' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    send_reply(email_inbox)
    conversation = ticket.ticket_conversations.last.conversation
    expect do
      send_reply(email_inbox, service_desk_conversation_id: conversation.id, message: { content: 'Second email' })
    end.not_to(change { ticket.ticket_conversations.count })
    expect(response).to have_http_status(:ok)
    expect(conversation.messages.outgoing.last.content).to eq('Second email')

    get "#{detail_path}/cockpit", headers: headers
    expect(response.parsed_body.dig('cockpit', 'conversations')).to include(
      a_hash_including('id' => conversation.id.to_s, 'inbox_id' => email_inbox.id.to_s, 'channel' => 'email')
    )
    get "#{detail_path}/timeline", headers: headers, params: { view: 'conversations' }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Second email')
  end

  it 'uses the native linked thread when the profile can reply in the inbox but cannot create ticket links' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    send_reply(email_inbox)
    conversation = ticket.ticket_conversations.last.conversation
    sd_account_user.update!(custom_role: linked_operator_role)
    expect do
      send_reply(email_inbox, service_desk_conversation_id: conversation.id)
    end.to change { conversation.messages.outgoing.count }.by(1)
    expect(response).to have_http_status(:ok)

    another = create(:channel_email, account: sd_account).inbox
    create(:inbox_member, inbox: another, user: sd_user)
    expect { send_reply(another) }.not_to(change { ticket.ticket_conversations.count })
    expect(response).to have_http_status(:unauthorized)
  end

  it 'keeps internal notes in the thread only for profiles with note access' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    send_reply(email_inbox)
    JrcServiceDesk::AddNoteService.new(user_context: sd_context).call(
      ticket_id: ticket.id, attributes: { body: 'Internal thread note', visibility: 'internal' }, idempotency_key: 'thread-internal'
    )
    get "#{detail_path}/timeline", headers: headers, params: { view: 'thread' }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Internal thread note', 'Reply from this ticket')

    sd_account_user.update!(custom_role: linked_operator_role)
    get "#{detail_path}/timeline", headers: headers, params: { view: 'thread' }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Reply from this ticket')
    expect(response.body).not_to include('Internal thread note')
  end

  it 'uses the existing WhatsApp conversation only while the native reply window is open' do
    create(:inbox_member, inbox: whatsapp_inbox, user: sd_user)
    conversation = create(:conversation, inbox: whatsapp_inbox, account: sd_account, contact: sd_contact)
    JrcServiceDesk::LinkConversationService.new(user_context: sd_context).call(ticket_id: ticket.id, conversation_id: conversation.id)
    attributes = { service_desk_conversation_id: conversation.id }
    expect { send_reply(whatsapp_inbox, attributes) }.not_to(change { conversation.messages.outgoing.count })
    expect(response).to have_http_status(:unauthorized)

    create(:message, conversation: conversation, inbox: whatsapp_inbox, account: sd_account, message_type: :incoming, sender: sd_contact)
    expect { send_reply(whatsapp_inbox, attributes) }.to change { conversation.messages.outgoing.count }.by(1)
    expect(response).to have_http_status(:ok)
  end

  it 'rejects unrelated contacts, unlinked conversation IDs and tickets outside the operator unit' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    different_contact = create(:contact, account: sd_account)
    unrelated = create(:conversation, account: sd_account, inbox: email_inbox, contact: sd_contact)
    other_member = create(:jrc_sd_membership, unit: sd_other_unit, account_user: create(:account_user, account: sd_account))
    inaccessible = sd_ticket(unit: sd_other_unit, status: create(:jrc_sd_status, unit: sd_other_unit),
                             priority: create(:jrc_sd_priority, unit: sd_other_unit), created_by_membership: other_member)
    expect do
      send_reply(email_inbox, contact_id: different_contact.id)
      expect(response).to have_http_status(:unauthorized)
      send_reply(email_inbox, service_desk_conversation_id: unrelated.id)
      expect(response).to have_http_status(:not_found)
      send_reply(email_inbox, service_desk_ticket_id: inaccessible.id)
      expect(response).to have_http_status(:not_found)
    end.not_to(change(JrcServiceDesk::TicketConversation, :count))
    expect(unrelated.messages).to be_empty
  end

  it 'requires access to the native inbox even when the operator can act on the ticket' do
    expect { send_reply(email_inbox) }.not_to(change { ticket.ticket_conversations.count })
    expect(response).to have_http_status(:unauthorized)
  end
end
