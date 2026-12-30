require 'rails_helper'

RSpec.describe JrcBrokerMetaDelivery do
  let(:account) { create(:account) }
  let(:inbox) { create(:channel_api, account: account).inbox }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:team) { create(:team, account: account, allow_auto_assign: false) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, team: team, assignee: agent, status: :open) }
  let(:origin) { 'https://broker.example.test' }
  let(:organization) { SecureRandom.uuid }
  let(:integration) { SecureRandom.uuid }
  let(:channel) { SecureRandom.uuid }
  let(:callback) { "#{origin}/v1/integrations/chatwoot/#{integration}/events" }
  let(:scope) do
    {
      'JRC_META_API_INBOX' => "#{account.id}/#{inbox.id}", 'JRC_META_API_WEBHOOK_URL' => callback,
      'JRC_META_API_CLOCK_SCOPE' => "#{organization}/#{channel}/#{integration}/#{account.id}/#{inbox.id}",
      'JRC_META_API_INGRESS_TOKEN_ID' => '73', 'JRC_META_API_DESTINATION_REVISION' => '12',
      'JRC_BROKER_ENABLED' => 'true', 'JRC_BROKER_ALLOWED_ORIGINS' => origin
    }
  end
  let(:reply) do
    create(:message, account: account, inbox: inbox, conversation: conversation, sender: agent,
                     message_type: :outgoing, private: false, content: 'Resposta de teste')
  end

  before do
    inbox.channel.update!(webhook_url: callback)
    create(:inbox_member, inbox: inbox, user: agent)
    team.members << agent
    JrcBrokerIntegration.create!(account: account, organization_id: organization, broker_origin: origin,
                                 destination_revision: 12, encrypted_control_key: 'synthetic')
    allow(JrcBroker::MetaApiInbox).to receive(:window_open?).and_return(true)
  end

  it 'captures one stable intent in the original transaction, without a QR binding' do
    with_modified_env(scope) do
      expect { reply }.to change(described_class, :count).by(1)
      row = described_class.find_by!(message_id: reply.id)
      expect(row.current_binding?).to be(true)
      expect(row.payload.dig('content_attributes', 'jrc_broker_outbound'))
        .to eq('intent_id' => row.delivery_id, 'integration_id' => integration, 'inbox_id' => inbox.id, 'state' => 'PENDING', 'version' => 1)
      expect(JrcBrokerWebhookObligation.exists?(message_id: reply.id)).to be(false)
      expect(Webhooks::Trigger).to receive(:execute).once
      2.times { JrcBroker::MetaDeliveryJob.perform_now(row.id) }
      expect(row.reload.state).to eq('delivered')
      expect(row.payload).to eq({})
      expect(reply.reload.content_attributes.dig('jrc_broker_outbound', 'state')).to eq('PENDING')
    end
  end

  it 'settles a recovered lease without repeating a confirmed response' do
    with_modified_env(scope) do
      row = described_class.find_by!(message_id: reply.id)
      row.update!(state: 'running', attempts: 1, lease_token: SecureRandom.uuid, lease_until: 1.minute.ago)
      proof = { 'version' => 1, 'state' => 'SENT', 'canonical_message_id' => SecureRandom.uuid, 'provider_message_id' => 'wamid.test' }
      JrcBroker::OutboundReceipt.new(reply, status: 'sent', proof: proof).perform
      expect(Webhooks::Trigger).not_to receive(:execute)
      JrcBroker::MetaDeliveryJob.perform_now(row.id)
      expect(row.reload.state).to eq('delivered')
      expect(reply.reload.sent?).to be(true)
    end
  end

  it 'keeps private and mirrored messages out of the outbox' do
    with_modified_env(scope) do
      attrs = { 'jrc_broker_message_id' => SecureRandom.uuid }
      mirror = build(:message, account: account, inbox: inbox, conversation: conversation, sender: agent,
                               message_type: :outgoing, private: false, content_attributes: attrs)
      mirror.jrc_meta_token_id = 73
      expect { mirror.save! }.not_to change(described_class, :count)
      expect do
        create(:message, account: account, inbox: inbox, conversation: conversation, sender: agent, message_type: :outgoing, private: true)
      end.not_to change(described_class, :count)
    end
  end

  it 'rejects expired service windows at dispatch without retrying outside the window' do
    with_modified_env(scope) do
      row = described_class.find_by!(message_id: reply.id)
      allow(JrcBroker::MetaApiInbox).to receive(:window_open?).and_return(false)
      expect(Webhooks::Trigger).not_to receive(:execute)
      JrcBroker::MetaDeliveryJob.perform_now(row.id)
      expect(row.reload.state).to eq('rejected')
    end
  end

  it 'rejects loss of membership and destination changes before dispatch' do
    with_modified_env(scope) do
      row = described_class.find_by!(message_id: reply.id)
      team.members.delete(agent)
      expect(row.reload.current_binding?).to be(false)
      team.members << agent
      with_modified_env('JRC_META_API_CLOCK_SCOPE' => scope.fetch('JRC_META_API_CLOCK_SCOPE').sub(channel, SecureRandom.uuid)) do
        expect(row.reload.current_binding?).to be(false)
      end
      with_modified_env('JRC_META_API_INBOX' => nil) { expect(row.reload.current_binding?).to be(false) }
      JrcBrokerIntegration.find_by!(account: account).update!(destination_revision: 13)
      expect(row.reload.current_binding?).to be(false)
    end
  end

  it 'does not create an official intent when disabled' do
    with_modified_env('JRC_META_API_INBOX' => nil) { expect { reply }.not_to change(described_class, :count) }
  end

  it 'refuses a second delivery path when the inbox already has an instance binding' do
    JrcBrokerInboxBinding.create!(account: account, inbox: inbox, integration_id: integration, instance_id: SecureRandom.uuid)
    with_modified_env(scope) do
      expect(JrcBroker::MetaApiInbox.current_binding(inbox)).to be_nil
      message = build(:message, account: account, inbox: inbox, conversation: conversation, sender: agent, message_type: :outgoing, private: false)
      expect(message).not_to be_valid
      expect(message.errors[:base]).to include('JRC_META_REPLY_NOT_AUTHORIZED')
    end
  end
end
