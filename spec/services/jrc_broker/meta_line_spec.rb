require 'rails_helper'

RSpec.describe JrcBroker::MetaLine do
  let(:account) { create(:account) }
  let(:inbox) { create(:channel_api, account: account).inbox }
  let(:integration) { double(destination_revision: 1, organization_id: SecureRandom.uuid) }
  let(:remote) { double('api') }
  let(:context) { double(account: account, client: remote, integration: integration) }
  let(:line) { described_class.new(context, inbox.id) }
  let(:result) do
    { 'protocol' => 'jrc-meta-line/1', 'inbox' => inbox.id, 'account' => account.id,
      'revision' => 1, 'mode' => 'NATIVE', 'guarded' => true, 'enabled' => false }
  end

  it 'reads the exact account and refuses a stale or substituted inbox' do
    allow(remote).to receive(:meta_line).with(inbox.id, { action: 'status' }).and_return(result)
    expect(line.status).to eq(result)
    %w[inbox account revision protocol].each do |k|
      allow(remote).to receive(:meta_line).and_return(result.merge(k => 'wrong'))
      expect { line.status }.to raise_error(JrcBroker::Client::Error)
    end
  end

  it 'does not sync or send while observation is active' do
    expect(remote).to receive(:meta_line).once.and_return(result)
    expect { line.sync('0') }.to raise_error(JrcBroker::Client::Error)
  end

  it 'requires an exact account and inbox even if a relay was enabled remotely' do
    allow(remote).to receive(:meta_line).with(inbox.id, { action: 'status' })
                                        .and_return(result.merge('mode' => 'RELAY', 'guarded' => false,
                                                                 'enabled' => true, 'integration' => SecureRandom.uuid))
    with_modified_env(JRC_META_RELAY_BOXES: "#{account.id}/#{inbox.id}0") do
      expect { line.sync('0') }.to raise_error(JrcBroker::Client::Error)
    end
  end

  it 'imports each authorized text once without triggering native message callbacks' do
    inbox.update_columns(enable_auto_assignment: false, greeting_enabled: false)
    inbox.channel.update_columns(webhook_url: nil)
    grant = result.merge('mode' => 'RELAY', 'guarded' => false, 'enabled' => true, 'integration' => SecureRandom.uuid)
    item = { 'cursor' => '1', 'id' => SecureRandom.uuid, 'contact' => SecureRandom.uuid, 'conversation' => SecureRandom.uuid,
             'phone' => '5511999990101', 'stamp' => 1.minute.ago.to_i.to_s, 'text' => 'Synthetic' }
    allow(remote).to receive(:meta_line).with(inbox.id, { action: 'status' }).and_return(grant)
    allow(remote).to receive(:meta_line).with(inbox.id, { action: 'incoming', after: '0' }).and_return(result.merge('items' => [item]))
    with_modified_env(JRC_META_RELAY_BOXES: "#{account.id}/#{inbox.id}") do
      expect { expect(line.sync('0')).to eq(imported: 1, cursor: '1', more: false) }.to change(Message, :count).by(1)
      expect { expect(line.sync('0')[:imported]).to eq(0) }.not_to change(Message, :count)
      expect(inbox.conversations.last).to be_open
    end
  end

  it 'refuses an inbox in another account' do
    other = create(:channel_api, account: create(:account)).inbox
    expect { described_class.new(context, other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
