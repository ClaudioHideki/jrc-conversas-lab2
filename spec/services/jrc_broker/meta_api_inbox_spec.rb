require 'rails_helper'

RSpec.describe JrcBroker::MetaApiInbox, type: :request do
  let(:account) { create(:account) }
  let(:inbox) { create(:channel_api, account: account).inbox }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:team) { create(:team, account: account, allow_auto_assign: false) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, team: team, assignee: nil, status: :open) }
  let(:path) { api_v1_account_conversation_assignments_url(account_id: account.id, conversation_id: conversation.display_id) }
  let(:callback) { "https://broker.example.test/v1/integrations/chatwoot/#{SecureRandom.uuid}/events" }
  let(:scope) { { 'JRC_META_API_INBOX' => "#{account.id}/#{inbox.id}", 'JRC_META_API_WEBHOOK_URL' => callback } }

  before do
    inbox.channel.update!(webhook_url: callback)
    allow(described_class).to receive(:current_binding).and_return({ binding_digest: 'bound' })
    create(:inbox_member, inbox: inbox, user: agent)
    team.members << agent
  end

  it 'emits a distinct signed event only for an explicitly accepted team conversation' do
    with_modified_env(scope) do
      expect do
        post path, params: { assignee_id: agent.id }, headers: agent.create_new_auth_token, as: :json
      end.to have_enqueued_job(JrcBroker::HumanAcceptanceJob).once
      expect(response).to have_http_status(:success)
      expect(conversation.reload.assignee_id).to eq(agent.id)
    end
  end

  it 'does not interpret automatic assignments or API assignments as acceptance' do
    with_modified_env(scope) do
      expect do
        Conversations::AssignmentService.new(conversation: conversation, assignee_id: agent.id).perform
        post path, params: { assignee_id: agent.id }, headers: { api_access_token: agent.access_token.token }, as: :json
      end.not_to have_enqueued_job(JrcBroker::HumanAcceptanceJob)
    end
  end

  it 'leaves an unselected inbox untouched' do
    with_modified_env(scope.merge('JRC_META_API_INBOX' => "#{account.id}/#{inbox.id + 1}")) do
      expect do
        post path, params: { assignee_id: agent.id }, headers: agent.create_new_auth_token, as: :json
      end.not_to have_enqueued_job(JrcBroker::HumanAcceptanceJob)
      expect(conversation.reload.assignee_id).to eq(agent.id)
    end
  end

  it 'does not send a stale acceptance after loss of team membership' do
    with_modified_env(scope) do
      conversation.update!(assignee: agent)
      team.members.delete(agent)
      expect(Webhooks::Trigger).not_to receive(:execute)
      JrcBroker::HumanAcceptanceJob.perform_now(account.id, inbox.id, conversation.id, team.id, agent.id, Time.current.utc.iso8601, SecureRandom.uuid, 'bound')
    end
  end

  it 'correlates the signed callback to the displayed conversation without sending the message body' do
    with_modified_env(scope) do
      conversation.update!(assignee: agent)
      delivery_id = SecureRandom.uuid
      accepted_at = Time.current.utc.iso8601(6)
      event = { event: 'jrc_human_accepted', version: 1, account: { id: account.id }, inbox: { id: inbox.id },
                conversation: { id: conversation.display_id, inbox_id: inbox.id }, team_id: team.id, agent_id: agent.id,
                accepted_at: accepted_at, delivery_id: delivery_id }
      expect(Webhooks::Trigger).to receive(:execute)
        .with(callback, event, :api_inbox_webhook, secret: inbox.channel.secret, delivery_id: delivery_id, strict: true).once
      JrcBroker::HumanAcceptanceJob.perform_now(account.id, inbox.id, conversation.id, team.id, agent.id, accepted_at, delivery_id, 'bound')
      JrcBroker::HumanAcceptanceJob.perform_now(account.id, inbox.id, conversation.id, team.id, agent.id, accepted_at, delivery_id, 'other')
    end
  end

  it 'only accepts a clock from the configured API token and ignores later history' do
    with_modified_env(scope.merge('JRC_META_API_INGRESS_TOKEN_ID' => '73')) do
      attrs = { 'jrc_broker_message_id' => SecureRandom.uuid, 'jrc_meta_clock_version' => 1, 'jrc_meta_received_at' => 25.hours.ago.to_i }
      old = build(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content_attributes: attrs)
      expect(old).not_to be_valid
      expect(old.errors[:base]).to include('JRC_META_CLOCK_UNAUTHORIZED')
      old.jrc_meta_token_id = 73
      old.save!
      create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming,
                       content_attributes: { 'jrc_broker_historical' => true })
      expect(conversation.can_reply?).to be(false)
      fresh = build(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming,
                              content_attributes: attrs.merge('jrc_broker_message_id' => SecureRandom.uuid, 'jrc_meta_received_at' => 1.minute.ago.to_i))
      fresh.jrc_meta_token_id = 73
      fresh.save!
      expect(fresh.reload.content_attributes['jrc_meta_received_at']).to be_an(Integer)
      expect(conversation.can_reply?).to be(true)
      travel 24.hours do
        expect(conversation.can_reply?).to be(false)
      end
    end
  end

  it 'does not open the window for a verified clock on a private, historical or unrelated message' do
    with_modified_env(scope.merge('JRC_META_API_INGRESS_TOKEN_ID' => '73')) do
      other = create(:conversation, account: account, inbox: inbox, status: :open)
      [{ private: true }, { content_attributes: { 'jrc_broker_historical' => true } },
       { additional_attributes: { 'jrc_broker_historical' => true } }, { conversation: other }].each do |overrides|
        clock = { 'jrc_broker_message_id' => SecureRandom.uuid, 'jrc_meta_clock_version' => 1, 'jrc_meta_received_at' => 1.minute.ago.to_i }
        attrs = clock.merge(overrides.fetch(:content_attributes, {}))
        message = build(:message, account: account, inbox: inbox, conversation: overrides.fetch(:conversation, conversation),
                                  message_type: :incoming, content_attributes: attrs, **overrides.except(:conversation, :content_attributes))
        message.jrc_meta_token_id = 73
        message.save!
      end
      expect(conversation.can_reply?).to be(false)
      expect(other.can_reply?).to be(true)
    end
  end

  it 'uses the original Meta clock, never the arrival time of a delayed mirror' do
    now = Time.current.to_i
    expect(described_class.open_at?(now - 86_399, now)).to be(true)
    expect(described_class.open_at?(now - 86_400, now)).to be(false)
    expect(described_class.open_at?(now + 1, now)).to be(false)
    expect(described_class.open_at?(nil, now)).to be(false)
  end

  it 'preserves private notes while rejecting public text with no verified customer clock' do
    with_modified_env(scope) do
      message = build(:message, account: account, inbox: inbox, conversation: conversation, sender: agent, message_type: :outgoing, private: false)
      expect(message).not_to be_valid
      expect(message.errors[:base]).to include('CUSTOMER_SERVICE_WINDOW_CLOSED')
      message.private = true
      expect(message).to be_valid
    end
  end
end
