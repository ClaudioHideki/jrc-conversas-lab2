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
    reply = conversation.messages.outgoing.sole
    expect(reply).to have_attributes(content: 'Reply from this ticket', sender: sd_user)
    get "#{detail_path}/timeline", params: { view: 'thread' }, headers: headers
    expect(response.parsed_body.dig('timeline', 'items')).to include(a_hash_including('id' => reply.id.to_s, 'delivery_state' => 'queued'))
  end

  it 'shows the uploaded file in the thread and Files tab and sends it as an email attachment after scanning' do
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    file = Rails.root.join('spec/assets/avatar.png')
    upload = fixture_file_upload(file, 'image/png')
    scan = { 'service_desk_scan_state' => 'clean', 'service_desk_scan_adapter' => 'clamav-instream-v1',
             'service_desk_scan_sha256' => Digest::SHA256.file(file).hexdigest,
             'service_desk_scanned_at' => Time.current.iso8601(6) }
    allow(JrcServiceDesk::AttachmentScanner).to receive(:new).and_return(instance_double(JrcServiceDesk::AttachmentScanner, scan: scan))
    allow(ConversationReplyMailer).to receive(:delivery_method).and_return(:test)

    post path, headers: headers, params: {
      contact_id: sd_contact.id, inbox_id: email_inbox.id, service_desk_ticket_id: ticket.id,
      message: { content: 'Arquivo do chamado', attachments: [upload] }
    }
    reply = ticket.ticket_conversations.last.conversation.messages.outgoing.last
    attachment = reply.attachments.sole
    expect(attachment.file.blob.metadata['service_desk_scan_state']).to eq('unavailable')

    failure = -> { "Email delivery failed: #{reply.reload.external_error.inspect}" }
    with_modified_env SMTP_ADDRESS: 'smtp.example.test' do
      expect { SendReplyJob.perform_now(reply.id) }.to change { ActionMailer::Base.deliveries.size }.by(1), failure
    end
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([sd_contact.email])
    expect(mail.attachments[file.basename.to_s].body.decoded).to eq(file.binread)

    listed_attachment = a_hash_including('filename' => file.basename.to_s, 'scan_state' => 'clean')
    %w[thread files].each do |view|
      get "#{detail_path}/timeline", params: { view: view }, headers: headers.merge('Accept' => 'application/json')
      expect(response.status).to eq(200), -> { "Timeline #{view}: #{response.body.first(500)}" }
      expect(response.parsed_body.dig('timeline', 'items')).to include(
        a_hash_including('id' => reply.id.to_s, 'attachments' => [listed_attachment], 'delivery_state' => 'sent')
      )
    end

    get "#{detail_path}/timeline/message/#{reply.id}/attachments/#{attachment.id}", headers: headers
    expect(response.body).to eq(file.binread)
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

  it 'opens the native email conversation using the requester directory address' do
    email = 'directory-requester@example.test'
    sd_contact.update!(email: nil)
    sd_contact.contact_points.create!(account: sd_account, kind: 'corporate_email', value: email)
    create(:inbox_member, inbox: email_inbox, user: sd_user)

    get "/api/v1/accounts/#{sd_account.id}/contacts/#{sd_contact.id}/contactable_inboxes", headers: headers, params: { service_desk_reply: 'true' }
    expect(response.parsed_body.fetch('payload').pluck('inbox')).to include(
      a_hash_including('id' => email_inbox.id, 'service_desk_reply_channel' => 'email')
    )
    expect(sd_contact.reload.email).to be_nil

    send_reply(email_inbox, service_desk_open: true, message: nil)
    expect(response).to have_http_status(:ok)
    expect(sd_contact.reload.email).to eq(email)
    conversation = ticket.ticket_conversations.sole.conversation
    expect(conversation.contact_inbox.source_id).to eq(email)
    expect(conversation.messages.outgoing).to be_empty
  end

  it 'requires administrative confirmation even when both requester addresses match' do
    email = sd_contact.email
    phone = sd_contact.phone_number
    sd_contact.update!(email: nil, phone_number: nil)
    sd_contact.contact_points.create!(account: sd_account, kind: 'email', value: email)
    sd_contact.contact_points.create!(account: sd_account, kind: 'phone', value: phone)
    existing = create(:contact, account: sd_account, name: sd_contact.name, email: email, phone_number: phone)
    create(:inbox_member, inbox: email_inbox, user: sd_user)
    values = { inbox_id: email_inbox.id, recipient_id: existing.id, reason: 'Verified with the requester' }

    send_reply(email_inbox)
    expect(response.parsed_body).to eq('code' => 'reply_recipient_ambiguous')
    post "#{detail_path}/reply_identity", headers: headers, params: values, as: :json
    expect(response).to have_http_status(:forbidden)

    sd_as_admin!
    expect do
      2.times do
        post "#{detail_path}/reply_identity", headers: headers, params: values, as: :json
        expect(response).to have_http_status(:ok)
      end
    end.to change { JrcServiceDesk::ReplyIdentity.active.count }.by(1)
    identity = JrcServiceDesk::ReplyIdentity.active.sole
    sd_account_user.update!(role: :agent)
    send_reply(email_inbox)
    expect(response).to have_http_status(:ok)
    conversation = ticket.ticket_conversations.sole.conversation
    expect(conversation).to have_attributes(contact: existing, inbox: email_inbox)
    expect(conversation.contact_inbox.source_id).to eq(email)
    expect(conversation.messages.outgoing.sole.sender).to eq(sd_user)
    expect(ticket.reload.requester).to eq(sd_contact)
    expect(sd_contact.reload.email).to be_nil
    expect(JrcServiceDesk::RequesterContactDetails.notification_recipient(existing, 'email')).to be_nil
    expect(ticket.ticket_events.where(event_type: 'reply_identity_confirmed').count).to eq(1)
    sd_contact.contact_points.find_by!(kind: 'email').update!(value: 'changed@example.test')
    send_reply(email_inbox)
    expect(response.parsed_body).to eq('code' => 'reply_identity_unconfirmed')
    sd_contact.contact_points.find_by!(kind: 'email').update!(value: email)

    sd_as_admin!
    delete "#{detail_path}/reply_identity", headers: headers, as: :json,
                                           params: { inbox_id: email_inbox.id, identity_id: identity.id, reason: 'Superseded by review' }
    expect(response).to have_http_status(:ok)
    expect(identity.reload.revoked_at).to be_present
    expect { JrcServiceDesk::ReplyIdentityDelivery.authorize!(conversation.messages.outgoing.sole) }.to raise_error(Pundit::NotAuthorizedError)
    send_reply(email_inbox)
    expect(response.parsed_body).to eq('code' => 'reply_recipient_ambiguous')
  end

  it 'denies candidates from another account, outside the ticket company, or representing a group' do
    sd_as_admin!
    phone = sd_contact.phone_number
    sd_contact.update!(phone_number: nil)
    sd_contact.contact_points.create!(account: sd_account, kind: 'whatsapp', value: phone)
    outside = JrcCustomers::Company.create!(account: sd_account, name: 'Unrelated enterprise')
    outside_contact = create(:contact, account: sd_account, company_id: outside.id, phone_number: phone)
    foreign_contact = create(:contact, account: sd_foreign_account, phone_number: phone)
    group = create(:contact, account: sd_account, identifier: 'jrc-group-synthetic')
    [outside_contact, foreign_contact, group].each do |contact|
      post "#{detail_path}/reply_identity", headers: headers, as: :json,
                                           params: { inbox_id: whatsapp_inbox.id, recipient_id: contact.id, reason: 'Synthetic review' }
      expect(response).to have_http_status(contact == foreign_contact ? :not_found : :unprocessable_entity)
    end
    expect(JrcServiceDesk::ReplyIdentity.count).to eq(0)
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
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('code')).to eq('reply_window_closed')

    create(:message, conversation: conversation, inbox: whatsapp_inbox, account: sd_account, message_type: :incoming, sender: sd_contact)
    expect { send_reply(whatsapp_inbox, attributes) }.to change { conversation.messages.outgoing.count }.by(1)
    expect(response).to have_http_status(:ok)
  end

  it 'lets an agent register a missing requester phone and reply through the authorized WhatsApp inbox' do
    sd_contact.update!(phone_number: nil)
    create(:inbox_member, inbox: whatsapp_inbox, user: sd_user)
    conversation = create(:conversation, inbox: whatsapp_inbox, account: sd_account, contact: sd_contact)
    JrcServiceDesk::LinkConversationService.new(user_context: sd_context).call(ticket_id: ticket.id, conversation_id: conversation.id)
    create(:message, conversation: conversation, inbox: whatsapp_inbox, account: sd_account, message_type: :incoming, sender: sd_contact)
    attributes = { service_desk_conversation_id: conversation.id }
    send_reply(whatsapp_inbox, attributes)
    expect(response).to have_http_status(:unprocessable_entity)

    contact_path = "/api/v1/accounts/#{sd_account.id}/contacts/#{sd_contact.id}"
    patch contact_path, headers: headers, params: { phone_number_if_missing: '+5511999991001' }, as: :json
    expect(response).to have_http_status(:ok)
    expect(conversation.messages.outgoing).to be_empty

    get "#{contact_path}/contactable_inboxes", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('payload').map { |row| row.dig('inbox', 'id') }).to include(whatsapp_inbox.id)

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

  it 'uses the normal API inbox webhook for a configured direct WhatsApp inbox' do
    origin = 'https://conversas.example.test'
    url = 'https://evolution.example.test/chatwoot/webhook/support'
    channel = create(:channel_api, account: sd_account, webhook_url: url)
    inbox = channel.inbox
    create(:inbox_member, inbox: inbox, user: sd_user)
    channel.update!(additional_attributes: {
                      Messages::DirectWaidRetryGuard::SETTING => {
                        'version' => 1, 'account_id' => sd_account.id, 'inbox_id' => inbox.id,
                        'origin' => origin, 'webhook_url_sha256' => Digest::SHA256.hexdigest(url)
                      }
                    })

    with_modified_env FRONTEND_URL: origin do
      contact_path = "/api/v1/accounts/#{sd_account.id}/contacts/#{sd_contact.id}/contactable_inboxes"
      get contact_path, headers: headers, params: { service_desk_reply: 'true' }
      expect(response.parsed_body.fetch('payload').pluck('inbox')).to include(
        a_hash_including('id' => inbox.id, 'service_desk_reply_channel' => 'whatsapp')
      )

      native_contact = a_hash_including(phone_number: sd_contact.phone_number)
      native_conversation = a_hash_including(id: a_kind_of(Integer), meta: a_hash_including(sender: native_contact))
      expect do
        perform_enqueued_jobs(only: EventDispatcherJob) { send_reply(inbox) }
      end.to have_enqueued_job(WebhookJob).with(
        url, a_hash_including(event: 'message_created', content: 'Reply from this ticket', conversation: native_conversation),
        :api_inbox_webhook, secret: channel.secret, delivery_id: anything
      )
      expect(response).to have_http_status(:ok)
      conversation = ticket.ticket_conversations.sole.conversation
      reply = conversation.messages.outgoing.sole
      expect(conversation).to have_attributes(inbox_id: inbox.id, contact_id: sd_contact.id)
      expect(reply.webhook_data.dig(:conversation, :id)).to eq(conversation.display_id)
      expect(JrcBrokerWebhookObligation.exists?(message_id: reply.id)).to be(false)
      get "#{detail_path}/timeline", params: { view: 'thread' }, headers: headers
      expect(response.parsed_body.dig('timeline', 'items')).to include(a_hash_including('id' => reply.id.to_s, 'delivery_state' => 'unknown'))

      phone = sd_contact.phone_number
      sd_contact.update!(phone_number: nil)
      sd_contact.contact_points.create!(account: sd_account, kind: 'whatsapp', value: phone)
      recipient = create(:contact, account: sd_account, phone_number: phone, email: nil, identifier: "#{phone.delete_prefix('+')}@s.whatsapp.net")
      verified = create(:conversation, account: sd_account, inbox: inbox, contact: recipient)
      sd_as_admin!
      post "#{detail_path}/reply_identity", headers: headers, as: :json,
                                           params: { inbox_id: inbox.id, recipient_id: recipient.id, conversation_id: verified.id, reason: 'Verified direct JID' }
      expect(response).to have_http_status(:ok)
      expect { send_reply(inbox) }.not_to change(Conversation, :count)
      expect(response).to have_http_status(:ok)
      expect(verified.messages.outgoing.count).to eq(1)
    end
  end

  context 'with a connected Broker WhatsApp inbox' do
    let(:origin) { 'https://broker.example.test' }
    let(:integration_id) { SecureRandom.uuid }
    let(:broker_inbox) do
      create(:channel_api, account: sd_account, webhook_url: "#{origin}/v1/integrations/chatwoot/#{integration_id}/events").inbox
    end

    around do |example|
      with_modified_env JRC_BROKER_ENABLED: 'true', JRC_BROKER_ALLOWED_ORIGINS: origin do
        example.run
      end
    end

    before do
      sd_account.enable_features!('jrc_broker')
      JrcBrokerIntegration.create!(account: sd_account, broker_origin: origin, organization_id: SecureRandom.uuid,
                                   destination_revision: 1, encrypted_control_key: 'synthetic-not-used')
      JrcBrokerInboxBinding.create!(account: sd_account, inbox: broker_inbox, integration_id: integration_id, instance_id: SecureRandom.uuid)
      create(:inbox_member, inbox: broker_inbox, user: sd_user)
    end

    def record_broker_conversation(conversation, revision: 1)
      binding = JrcBrokerInboxBinding.find_by!(inbox: broker_inbox)
      integration = JrcBrokerIntegration.find_by!(account: sd_account)
      JrcBrokerHistoryReceipt.create!(
        account: sd_account, inbox: broker_inbox, contact: conversation.contact, conversation: conversation,
        receipt_id: SecureRandom.uuid, organization_id: integration.organization_id, integration_id: binding.integration_id,
        history_account_identity: SecureRandom.uuid, source_id: SecureRandom.uuid, broker_conversation_id: SecureRandom.uuid,
        record_kind: 'CHAT', request_hash: 'a' * 64,
        recipient: { 'kind' => 'INDIVIDUAL', 'jid' => "#{conversation.contact.phone_number.delete_prefix('+')}@s.whatsapp.net" },
        origin_context: { 'instance_id' => binding.instance_id, 'destination_revision' => revision }, created_at: Time.current
      )
    end

    it 'uses the existing WhatsApp thread from the current connection even if a newer local thread was linked' do
      existing = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact, status: :resolved,
                                      additional_attributes: { jrc_broker_historical: true })
      draft = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact, contact_inbox: existing.contact_inbox)
      record_broker_conversation(existing)
      JrcServiceDesk::LinkConversationService.new(user_context: sd_context).call(ticket_id: ticket.id, conversation_id: draft.id)
      attributes = { service_desk_conversation_id: draft.id }

      expect { send_reply(broker_inbox, attributes.merge(service_desk_open: true)) }.not_to change(Message, :count)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['id']).to eq(existing.display_id)
      expect { send_reply(broker_inbox, attributes) }.not_to change(Conversation, :count)
      expect(response).to have_http_status(:ok)
      expect(ticket.ticket_conversations.pluck(:conversation_id)).to contain_exactly(draft.id, existing.id)
      expect(draft.messages.outgoing).to be_empty
      message = existing.messages.outgoing.sole
      expect(JrcBrokerWebhookObligation.find_by!(message_id: message.id).payload.dig('conversation', 'id')).to eq(existing.display_id)
    end

    it 'does not select a thread confirmed only by a previous connection revision' do
      stale = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact,
                                   additional_attributes: { jrc_broker_historical: true })
      current = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact,
                                     contact_inbox: stale.contact_inbox, last_activity_at: 1.hour.ago)
      JrcBrokerIntegration.find_by!(account: sd_account).update!(destination_revision: 2)
      record_broker_conversation(stale)

      send_reply(broker_inbox, service_desk_open: true)

      expect(response).to have_http_status(:ok)
      expect(ticket.ticket_conversations.sole.conversation).to eq(current)
    end

    it 'creates no delivery when two distinct threads are confirmed for the same number and connection' do
      first = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact)
      second = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact, contact_inbox: first.contact_inbox)
      record_broker_conversation(first)
      record_broker_conversation(second)

      expect { send_reply(broker_inbox) }.not_to change(JrcBrokerWebhookObligation, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['code']).to eq('reply_conversation_unconfirmed')
      expect(ticket.ticket_conversations).to be_empty
    end

    it 'reuses the closed local thread with inbound history when there is no current thread or broker mapping' do
      existing = create(:conversation, account: sd_account, inbox: broker_inbox, contact: sd_contact, status: :resolved)
      create(:message, conversation: existing, inbox: broker_inbox, account: sd_account, message_type: :incoming, sender: sd_contact)
      existing.update!(status: :resolved)

      expect { send_reply(broker_inbox, service_desk_open: true) }.not_to change(Conversation, :count)
      expect(response).to have_http_status(:ok)
      expect(ticket.ticket_conversations.sole.conversation).to eq(existing)
    end

    it 'offers only supported authorized channels and creates the first WhatsApp reply in the chosen inbox' do
      unavailable = create(:channel_api, account: sd_account).inbox
      unavailable.update!(name: 'WhatsApp desconectado')
      create(:inbox_member, inbox: unavailable, user: sd_user)
      create(:channel_email, account: sd_account)

      send_reply(unavailable)
      expect(response.parsed_body).to eq('code' => 'reply_channel_unavailable')

      contact_path = "/api/v1/accounts/#{sd_account.id}/contacts/#{sd_contact.id}/contactable_inboxes"
      get contact_path, headers: headers, params: { service_desk_reply: 'true' }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('payload').pluck('inbox')).to contain_exactly(
        a_hash_including('id' => broker_inbox.id, 'service_desk_reply_channel' => 'whatsapp')
      )

      send_reply(broker_inbox)
      expect(response).to have_http_status(:ok)
      conversation = ticket.ticket_conversations.sole.conversation
      expect(conversation).to have_attributes(inbox_id: broker_inbox.id, contact_id: sd_contact.id, assignee_id: sd_user.id)
      message = conversation.messages.outgoing.sole
      obligation = JrcBrokerWebhookObligation.find_by!(message_id: message.id)
      expect(obligation.payload.dig('conversation', 'id')).to eq(conversation.display_id)
    end

    it 'distinguishes the WhatsApp callback acknowledgement from a provider delivery receipt' do
      send_reply(broker_inbox)
      message = ticket.ticket_conversations.sole.conversation.messages.outgoing.sole
      expect(message).to be_sent

      get "#{detail_path}/timeline", headers: headers, params: { view: 'thread' }
      expect(response.parsed_body.dig('timeline', 'items')).to include(a_hash_including('id' => message.id.to_s, 'delivery_state' => 'queued'))

      allow(SafeFetch).to receive(:fetch)
      JrcBroker::WebhookObligationJob.perform_now(JrcBrokerWebhookObligation.find_by!(message_id: message.id).id)
      get "#{detail_path}/timeline", headers: headers, params: { view: 'thread' }
      expect(response.parsed_body.dig('timeline', 'items')).to include(a_hash_including('id' => message.id.to_s, 'delivery_state' => 'dispatching'))

      proof = { 'version' => 1, 'canonical_message_id' => SecureRandom.uuid,
                'provider_message_id' => 'synthetic-provider-id', 'state' => 'DELIVERED' }
      JrcBroker::OutboundReceipt.new(message, status: 'delivered', proof: proof).perform
      get "#{detail_path}/timeline", headers: headers, params: { view: 'thread' }
      expect(response.parsed_body.dig('timeline', 'items')).to include(a_hash_including('id' => message.id.to_s, 'delivery_state' => 'delivered'))
    end

    it 'sends a first WhatsApp reply using the requester directory number shown on the ticket' do
      phone = '+5511999991001'
      sd_contact.update!(phone_number: nil)
      sd_contact.contact_points.create!(account: sd_account, kind: 'whatsapp', value: phone)
      get "#{detail_path}/cockpit", headers: headers
      expect(response.parsed_body.dig('ticket', 'requester', 'phone_number')).to eq(phone)
      expect(sd_contact.reload.phone_number).to be_nil

      send_reply(broker_inbox)
      expect(response).to have_http_status(:ok)
      expect(sd_contact.reload.phone_number).to eq(phone)
      message = ticket.ticket_conversations.sole.conversation.messages.outgoing.sole
      obligation = JrcBrokerWebhookObligation.find_by!(message_id: message.id)
      expect(obligation.payload.dig('conversation', 'meta', 'sender')).to include('phone_number' => phone, 'id' => sd_contact.id)
    end

    it 'does not use a requester directory number shared by a separate contact' do
      phone = '+5511999991001'
      sd_contact.update!(phone_number: nil)
      sd_contact.contact_points.create!(account: sd_account, kind: 'mobile', value: phone)
      create(:contact, account: sd_account, name: sd_contact.name, email: 'different@example.test', phone_number: phone)

      expect { send_reply(broker_inbox) }.not_to change(JrcBrokerWebhookObligation, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to eq('code' => 'reply_recipient_ambiguous')
      expect(sd_contact.reload.phone_number).to be_nil
      expect(ticket.ticket_conversations).to be_empty
    end

    it 'confirms the WhatsApp recipient among thirteen records and preserves portal history through subsequent sending' do
      email = sd_contact.email
      phone = sd_contact.phone_number
      sd_contact.update!(email: nil, phone_number: nil)
      sd_contact.contact_points.create!(account: sd_account, kind: 'email', value: email)
      sd_contact.contact_points.create!(account: sd_account, kind: 'whatsapp', value: phone)
      existing = create(:contact, account: sd_account, email: nil, phone_number: phone)
      11.times do |index|
        candidate = create(:contact, account: sd_account, name: "Imported record #{index}", identifier: "bemtevi:customer:#{index}")
        candidate.contact_points.create!(account: sd_account, kind: 'whatsapp', value: phone)
      end
      conversation = create(:conversation, account: sd_account, inbox: broker_inbox, contact: existing)
      portal = create(:channel_widget, account: sd_account).inbox
      portal_conversation = create(:conversation, account: sd_account, inbox: portal, contact: sd_contact)
      create(:jrc_sd_conversation_link, ticket: ticket, conversation: portal_conversation)
      portal_message = create(:message, account: sd_account, inbox: portal, conversation: portal_conversation)

      sd_as_admin!
      get "#{detail_path}/reply_identity", headers: headers, params: { inbox_id: broker_inbox.id }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('candidates').size).to eq(12)
      approval = { inbox_id: broker_inbox.id, recipient_id: existing.id, conversation_id: conversation.id, reason: 'Verified individual' }
      post "#{detail_path}/reply_identity", headers: headers, as: :json, params: approval
      expect(response.parsed_body['code']).to eq('reply_identity_unconfirmed')
      record_broker_conversation(conversation)
      post "#{detail_path}/reply_identity", headers: headers, as: :json, params: approval
      expect(response).to have_http_status(:ok)

      expect do
        send_reply(broker_inbox, service_desk_open: true, message: nil)
      end.not_to change(JrcBrokerWebhookObligation, :count)
      expect(response).to have_http_status(:ok)
      expect(ticket.ticket_conversations.pluck(:conversation_id)).to contain_exactly(conversation.id, portal_conversation.id)
      get "#{detail_path}/cockpit", headers: headers
      expect(response.parsed_body.dig('cockpit', 'conversations')).to include(
        a_hash_including('id' => conversation.id.to_s, 'customer_recipient' => true, 'inbox_id' => broker_inbox.id.to_s)
      )

      send_reply(broker_inbox, service_desk_conversation_id: conversation.id)
      expect(response).to have_http_status(:ok)
      message = conversation.messages.outgoing.sole
      obligation = JrcBrokerWebhookObligation.find_by!(message_id: message.id)
      expect(obligation.payload.dig('conversation', 'meta', 'sender')).to include('phone_number' => phone, 'id' => existing.id)
      expect(ticket.reload.requester).to eq(sd_contact)
      expect(sd_contact.reload.phone_number).to be_nil
      expect(portal_message.reload.conversation).to eq(portal_conversation)

      existing.update!(phone_number: '+5511999992222')
      send_reply(broker_inbox)
      expect(response.parsed_body).to eq('code' => 'reply_identity_unconfirmed')
      expect(conversation.messages.outgoing.count).to eq(1)
    end

    it 'reports a configured reply window without creating a conversation or a delivery' do
      broker_inbox.channel.update!(additional_attributes: { 'agent_reply_time_window' => '12' })

      expect { send_reply(broker_inbox) }.not_to change(JrcBrokerWebhookObligation, :count)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to eq('code' => 'reply_window_closed')
      expect(ticket.ticket_conversations).to be_empty
    end

    it 'opens and reuses the first WhatsApp conversation without sending a message' do
      expect do
        send_reply(broker_inbox, service_desk_open: true, message: nil)
        expect(response).to have_http_status(:ok)
        send_reply(broker_inbox, service_desk_open: true, message: nil)
        expect(response).to have_http_status(:ok)
      end.not_to change(JrcBrokerWebhookObligation, :count)

      conversation = ticket.ticket_conversations.sole.conversation
      expect(conversation).to have_attributes(inbox_id: broker_inbox.id, contact_id: sd_contact.id)
      expect(conversation.messages.outgoing).to be_empty
    end
  end
end
