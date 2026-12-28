require 'rails_helper'

RSpec.describe 'Broker historical message import', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:channel_api, account: account).inbox }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :resolved) }
  let(:organization) { SecureRandom.uuid }
  let(:integration) { SecureRandom.uuid }
  let(:path) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/jrc_history_import" }
  let(:payload) do
    { organization_id: organization, integration_id: integration, inbox_id: inbox.id,
      broker_message_id: SecureRandom.uuid, content: 'Synthetic archived text', direction: 'incoming',
      occurred_at: 5.days.ago.to_i, status: 'delivered' }
  end

  around do |example|
    with_modified_env(JRC_BROKER_ENABLED: 'true') { example.run }
  end

  before do
    account.enable_features!('jrc_broker')
    JrcBrokerIntegration.create!(account: account, organization_id: organization, broker_origin: 'https://broker.example.test',
                                 destination_revision: 1, encrypted_control_key: 'synthetic-not-decrypted')
    JrcBrokerInboxBinding.create!(account: account, inbox: inbox, integration_id: integration, instance_id: SecureRandom.uuid)
  end

  context 'with an expressly approved Meta observer and no control binding' do
    let(:headers) { { 'api_access_token' => admin.access_token.token } }
    let(:capability) { "/api/v1/accounts/#{account.id}/jrc_history_import/inboxes/#{inbox.id}" }
    let(:identity) { { organization_id: organization, integration_id: integration } }
    let(:target) { [organization, integration, account.id, inbox.id, 1].join('/') }

    before do
      JrcBrokerInboxBinding.find_by!(inbox: inbox).destroy!
      inbox.channel.update_columns(webhook_url: "https://broker.example.test/v1/integrations/chatwoot/#{integration}/events",
                                   secret: 'synthetic-test-only')
    end

    it 'refuses missing or stale approval, agents and a different callback' do
      [nil, "#{target}0"].each do |value|
        with_modified_env(JRC_BROKER_STANDBY_TARGET: value, JRC_BROKER_ALLOWED_ORIGINS: 'https://broker.example.test') do
          get capability, params: identity, headers: headers
          expect(response).to have_http_status(:not_found)
        end
      end
      with_modified_env(JRC_BROKER_STANDBY_TARGET: target, JRC_BROKER_ALLOWED_ORIGINS: 'https://broker.example.test') do
        get capability, params: identity, headers: { 'api_access_token' => agent.access_token.token }
        expect(response).not_to have_http_status(:ok)
        get capability, params: identity.merge(integration_id: SecureRandom.uuid), headers: headers
        expect(response).to have_http_status(:not_found)
        inbox.channel.update_column(:webhook_url, 'https://other.example.test/')
        get capability, params: identity, headers: headers
        expect(response).to have_http_status(:not_found)
      end
    end

    it 'creates only resolved observer conversations, never enables control and refuses outgoing history and live threads' do
      input = identity.merge(broker_contact_id: SecureRandom.uuid, broker_conversation_id: SecureRandom.uuid,
                             phone: '15550000001', name: 'Synthetic', occurred_at: 1.minute.ago.to_i)
      with_modified_env(JRC_BROKER_STANDBY_TARGET: target, JRC_BROKER_ALLOWED_ORIGINS: 'https://broker.example.test') do
        get capability, params: identity, headers: headers
        expect(response).to have_http_status(:ok)
        post path, params: payload, headers: headers, as: :json
        expect(response).not_to have_http_status(:ok)
        clear_enqueued_jobs
        post "#{capability}/bootstrap", params: input, headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        record = account.conversations.find_by!(display_id: response.parsed_body.fetch('conversation_id'))
        expect(record).to be_resolved
        url = "/api/v1/accounts/#{account.id}/conversations/#{record.display_id}/jrc_history_import"
        2.times do
          post url, params: payload, headers: headers, as: :json
          expect(response).to have_http_status(:ok)
        end
        post url, params: payload.merge(direction: 'outgoing', broker_message_id: SecureRandom.uuid), headers: headers, as: :json
        expect(response).not_to have_http_status(:ok)
        expect(record.messages.count).to eq(1)
        expect(record.reload).to be_resolved
          echo = payload.merge(direction: 'outgoing', observed: true, status: 'sent', broker_message_id: SecureRandom.uuid)
          %w[sent read delivered read].each do |state|
            post url, params: echo.merge(status: state), headers: headers, as: :json
            expect(response).to have_http_status(:ok)
          end
          expect(record.messages.outgoing.sole).to be_read
          expect(record.reload.can_reply?).to be(false)
          expect(record.messages.count).to eq(2)
          expect(record.messages.outgoing.sole.content_attributes['external_echo']).to be(true)
          post "/api/v1/accounts/#{account.id}/conversations/#{record.display_id}/messages",
               params: { content: 'Blocked', message_type: 'outgoing' }, headers: headers, as: :json
          expect(response).to have_http_status(:forbidden)
          expect(record.messages.count).to eq(2)
        expect(JrcBrokerInboxBinding.exists?(inbox_id: inbox.id)).to be(false)
        expect(enqueued_jobs).to be_empty
      end
    end
  end

  it 'imports both directions once without reopening, updating attendance or scheduling delivery and automation' do
    headers = { 'api_access_token' => admin.access_token.token }
    before_state = conversation.reload.attributes
    inputs = [payload, payload.merge(direction: 'outgoing', status: 'read', broker_message_id: SecureRandom.uuid)]
    clear_enqueued_jobs
    inputs.each do |input|
      2.times do
        post path, params: input, headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include('protocol' => 'jrc-history-import/1', 'broker_message_id' => input[:broker_message_id])
      end
    end
    messages = conversation.messages.where("source_id LIKE 'jrc-history:%'").reorder(:id)
    expect(messages.map do |message|
      [message.message_type, message.status, message.created_at.to_i, message.content_attributes['jrc_broker_historical']]
    end).to eq(inputs.map { |input| [input[:direction], input[:status], input[:occurred_at], true] })
    expect(conversation.reload.attributes).to eq(before_state)
    expect(enqueued_jobs).to be_empty
  end

  it 'rejects altered retries and another company or inbox before writing' do
    input = payload
    headers = { 'api_access_token' => admin.access_token.token }
    post path, params: input, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    [[input.merge(content: 'Changed'), :conflict], [input.merge(organization_id: SecureRandom.uuid), :conflict],
     [input.merge(inbox_id: create(:channel_api).inbox.id), :not_found],
     [input.merge(integration_id: SecureRandom.uuid), :conflict]].each do |invalid, status|
      expect { post path, params: invalid, headers: headers, as: :json }.not_to change(Message, :count)
      expect(response).to have_http_status(status)
    end
  end

  it 'advances the historical conversation clock without reopening or changing the responsible agent and without callbacks' do
    headers = { 'api_access_token' => admin.access_token.token }
    create(:inbox_member, inbox: inbox, user: agent)
    conversation.update_columns(last_activity_at: 10.days.ago, assignee_id: agent.id) # rubocop:disable Rails/SkipsModelValidations
    before_state = conversation.reload.attributes
    input = payload
    clear_enqueued_jobs

    2.times do
      post path, params: input, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
    end

    expect(conversation.reload.last_activity_at.to_i).to eq(input.fetch(:occurred_at))
    expect(conversation.attributes.except('last_activity_at')).to eq(before_state.except('last_activity_at'))
    expect(conversation.messages.count).to eq(1)
    expect(enqueued_jobs).to be_empty
  end

  it 'keeps the latest historical clock when older pages or repeated messages arrive later' do
    conversation.update_columns(last_activity_at: 10.days.ago) # rubocop:disable Rails/SkipsModelValidations
    input = payload
    headers = { 'api_access_token' => admin.access_token.token }
    clear_enqueued_jobs

    [input, input.merge(broker_message_id: SecureRandom.uuid, occurred_at: 8.days.ago.to_i), input].each do |item|
      post path, params: item, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
    end

    expect(conversation.reload.last_activity_at.to_i).to eq(input.fetch(:occurred_at))
    expect(conversation.messages.count).to eq(2)
    expect(enqueued_jobs).to be_empty
  end

  it 'advances historical delivery status monotonically without emitting live update callbacks' do
    input = payload.merge(direction: 'outgoing', status: 'sent')
    headers = { 'api_access_token' => admin.access_token.token }
    conversation
    clear_enqueued_jobs
    %w[sent read delivered].each do |status|
      post path, params: input.merge(status: status), headers: headers, as: :json
      expect(response).to have_http_status(:ok)
    end
    expect(conversation.messages.where("source_id LIKE 'jrc-history:%'").pluck(:status)).to eq(['read'])
    expect(enqueued_jobs).to be_empty
  end

  it 'refuses ordinary agents, revoked membership and disabled features' do
    input = payload
    post path, params: input, headers: { 'api_access_token' => agent.access_token.token }, as: :json
    expect(response).to have_http_status(:unauthorized)
    headers = { 'api_access_token' => admin.access_token.token }
    account.disable_features!('jrc_broker')
    post path, params: input, headers: headers, as: :json
    expect(response).to have_http_status(:not_found)
    account.enable_features!('jrc_broker')
    admin.account_users.find_by!(account: account).destroy!
    post path, params: input, headers: headers, as: :json
    expect(response).not_to have_http_status(:ok)
  end

  it 'advertises only the configured account and inbox through the authenticated capability' do
    get "/api/v1/accounts/#{account.id}/jrc_history_import/inboxes/#{inbox.id}",
        params: { organization_id: organization, integration_id: integration }, headers: { 'api_access_token' => admin.access_token.token }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('protocol' => 'jrc-history-import/1', 'inbox_id' => inbox.id, 'supports_text' => true)
  end

  it 'creates an unmapped historical contact and conversation silently and returns the same scoped bootstrap receipt on retry' do
    path = "/api/v1/accounts/#{account.id}/jrc_history_import/inboxes/#{inbox.id}/bootstrap"
    input = { organization_id: organization, integration_id: integration, broker_contact_id: SecureRandom.uuid,
              broker_conversation_id: SecureRandom.uuid, phone: '15550000001', name: 'Synthetic historical contact', occurred_at: 5.days.ago.to_i }
    headers = { 'api_access_token' => admin.access_token.token }
    clear_enqueued_jobs
    receipts = Array.new(2) do
      post path, params: input, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      response.parsed_body
    end
    expect(receipts.first).to eq(receipts.last)
    record = account.conversations.find_by!(display_id: receipts.first.fetch('conversation_id'))
    expect(record).to have_attributes(status: 'pending', assignee_id: nil, assignee_agent_bot_id: nil, team_id: nil)
    expect(record.created_at.to_i).to eq(input.fetch(:occurred_at))
    expect(account.contacts.where(phone_number: '+15550000001').count).to eq(1)
    expect(enqueued_jobs).to be_empty
    expect do
      post path, params: input.merge(organization_id: SecureRandom.uuid), headers: headers, as: :json
    end.not_to change(Conversation, :count)
    expect(response).not_to have_http_status(:ok)
  end
end
