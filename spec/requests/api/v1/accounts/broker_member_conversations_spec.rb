require 'rails_helper'

RSpec.describe 'Reading conversations as a Broker inbox member', type: :request do
  let(:account) { create(:account) }
  let(:reader) { create(:user, account: account) }
  let(:owner) { create(:user, account: account) }
  let(:inbox) { create(:channel_api, account: account).inbox }
  let(:membership) { create(:inbox_member, inbox: inbox, user: reader) }
  let(:binding) { JrcBrokerInboxBinding.create!(account: account, inbox: inbox, integration_id: SecureRandom.uuid, instance_id: SecureRandom.uuid) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: owner, status: :resolved) }
  let(:path) { "/api/v1/accounts/#{account.id}/conversations" }
  let(:headers) { reader.create_new_auth_token }

  around do |example|
    with_modified_env(JRC_BROKER_ENABLED: 'true') { example.run }
  end

  before do
    account.enable_features!('jrc_broker')
    JrcBrokerIntegration.create!(account: account, broker_origin: 'https://broker.example.test', organization_id: SecureRandom.uuid,
                                 destination_revision: 1, encrypted_control_key: 'disposable-fixture')
    membership
    binding
    inbox.update!(enable_auto_assignment: false)
    account.update!(custom_attributes: { 'jrc_human_assignment' => { 'connections' => { inbox.id.to_s => { 'visibility' => 'assigned_only' } } } })
    account.account_users.find_by!(user: reader).update!(custom_role: create(:custom_role, account: account, permissions: ['report_manage']))
  end

  it 'lists colleague, unassigned and bot conversations for an actual member while preserving writes and excluding other inboxes' do
    conversation
    waiting = create(:conversation, account: account, inbox: inbox, status: :pending)
    automated = create(:conversation, account: account, inbox: inbox, assignee_agent_bot_id: create(:agent_bot).id)
    create(:conversation, account: account, inbox: create(:inbox, account: account), assignee: owner)
    get path, headers: headers, params: { inbox_scope: 'member', assignee_type: 'me', status: 'all' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('data', 'meta', 'shared_scope', 'broker_member_inbox_ids')).to eq([inbox.id])
    expect(response.parsed_body.dig('data', 'payload').pluck('id')).to contain_exactly(conversation.display_id, waiting.display_id, automated.display_id)
    expect(response.parsed_body.dig('data', 'payload').pluck('broker_read_only')).to all(eq(true))

    get "#{path}/#{conversation.display_id}", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['broker_read_only']).to be(true)
    %w[messages attachments].each do |resource|
      get "#{path}/#{conversation.display_id}/#{resource}", headers: headers
      expect(response).to have_http_status(:ok)
    end
    expect do
      post "#{path}/#{conversation.display_id}/messages", headers: headers, params: { content: 'unauthorized', message_type: 'outgoing' }, as: :json
    end.not_to(change { conversation.messages.count })
    expect(response.status).to be_in([401, 403])
    post "#{path}/#{conversation.display_id}/assignments", headers: headers, params: { assignee_id: reader.id }, as: :json
    expect(response.status).to be_in([401, 403])
    expect(conversation.reload.assignee_id).to eq(owner.id)
  end

  it 'denies the new read grant after membership removal, for another account and for an unbound inbox' do
    reference = conversation.display_id
    membership.destroy!
    get "#{path}/#{reference}", headers: headers
    expect(response.status).to be_in([401, 403, 404])
    get "/api/v1/accounts/#{create(:account).id}/conversations/#{reference}", headers: headers
    expect(response.status).to be_in([401, 403, 404])
    create(:inbox_member, user: reader, inbox: inbox)
    binding.destroy!
    get "#{path}/#{reference}/messages", headers: headers
    expect(response.status).to be_in([401, 403, 404])
  end

  it 'delivers a member event once, then rechecks membership and binding for events already queued' do
    payload = { account_id: account.id, conversation_id: conversation.display_id }
    tokens = [reader.pubsub_token]
    expect(Conversations::EventVisibility.tokens(conversation)).to include(reader.pubsub_token)
    expect(Conversations::EventVisibility.broker_conversation(account, 'message.created', payload)).to eq(conversation)
    allow(ActionCable.server).to receive(:broadcast)
    ActionCableBroadcastJob.perform_now(tokens, 'message.created', payload, true)
    membership.destroy!
    ActionCableBroadcastJob.perform_now(tokens, 'message.created', payload, true)
    create(:inbox_member, user: reader, inbox: inbox)
    binding.destroy!
    ActionCableBroadcastJob.perform_now(tokens, 'message.created', payload, true)
    expect(ActionCable.server).to have_received(:broadcast).with(reader.pubsub_token, anything).once
  end

  it 'searches messages within the Broker read grant without extending it to another inbox of the same account' do
    other = create(:inbox, account: account, enable_auto_assignment: false)
    create(:inbox_member, inbox: other, user: reader)
    elsewhere = create(:conversation, inbox: other, account: account, assignee: owner)
    visible = create(:message, account: account, inbox: inbox, conversation: conversation, content: 'ScopedTestMessage')
    create(:message, account: account, inbox: other, conversation: elsewhere, content: 'ScopedTestMessage')
    get "/api/v1/accounts/#{account.id}/search/messages", params: { q: 'ScopedTestMessage' }, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('payload', 'messages').pluck('id')).to contain_exactly(visible.id)
  end
end
