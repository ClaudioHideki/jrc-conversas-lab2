require 'rails_helper'

RSpec.describe 'Legacy inbox history in the conversation timeline', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:current) { create(:channel_api, account: account).inbox }
  let(:old) { create(:channel_api, account: account).inbox }
  let(:contact) { create(:contact, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: current, contact: contact) }
  let(:legacy) { create(:conversation, account: account, inbox: old, contact: contact) }
  let(:instance_id) { SecureRandom.uuid }
  let(:integration_id) { SecureRandom.uuid }
  let(:legacy_history_account_identity) { SecureRandom.uuid }
  let(:cutover) { 2.days.ago.change(usec: 0) }
  let(:url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/legacy_history" }
  let(:headers) { agent.create_new_auth_token }
  let(:identity_health) do
    { integrationId: integration_id, instanceId: instance_id, inboxId: current.id, identityRevision: 2, phoneNumber: '+15555550100',
      identityApproved: true, identityStatus: 'CONFIRMED', checkedAt: Time.current.utc.iso8601 }
  end
  let(:settings) do
    {
      account_id: account.id, current_inbox_id: current.id, legacy_inbox_id: old.id,
      legacy_channel_id: old.channel_id, legacy_channel_type: old.channel_type,
      legacy_channel_updated_at: old.channel.updated_at.utc.iso8601(6),
      integration_id: integration_id, instance_id: instance_id, identity_revision: 2,
      legacy_history_account_identity: legacy_history_account_identity,
      number_sha256: Digest::SHA256.hexdigest('+15555550100'), valid_from: 1.month.ago.utc.iso8601,
      cutover_at: cutover.utc.iso8601
    }
  end

  around do |example|
    with_modified_env(JRC_BROKER_ENABLED: 'true', JRC_LEGACY_TIMELINE_BINDINGS_JSON: [settings].to_json) { example.run }
  end

  before do
    account.enable_features!('jrc_broker')
    create(:inbox_member, inbox: current, user: agent)
    create(:inbox_member, inbox: old, user: agent)
    JrcBrokerIntegration.create!(account: account, organization_id: SecureRandom.uuid, broker_origin: 'https://broker.example.test',
                                 destination_revision: 1, encrypted_control_key: 'synthetic-not-decrypted')
    JrcBrokerInboxBinding.create!(account: account, inbox: current, integration_id: integration_id, instance_id: instance_id,
                                  connection_state: { origin: identity_health, health: identity_health })
  end

  def add_message(target, **attributes)
    create(:message, { account: account, inbox: target.inbox, conversation: target, created_at: cutover - 1.day,
                       message_type: :incoming, private: false }.merge(attributes))
  end

  it 'reads the original once and excludes private, post-cutover and unrelated messages' do
    original = add_message(legacy)
    add_message(legacy, private: true)
    add_message(legacy, created_at: cutover)
    add_message(create(:conversation, account: account, inbox: old))
    expect { get url, headers: headers }.not_to change(Message, :count)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['payload']).to contain_exactly(include('id' => original.id, 'legacy_history' => true, 'legacy_inbox_name' => old.name))
  end

  it 'does not expose original rows after membership is revoked' do
    add_message(legacy)
    agent.inbox_members.find_by!(inbox: old).destroy!
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['payload']).to eq([])
  end

  it 'uses the original time and stable cursor for equal timestamps' do
    duplicated_time = cutover - 1.day
    originals = Array.new(21) { add_message(legacy, created_at: duplicated_time) }
    get url, headers: headers
    first_page = response.parsed_body
    expect(first_page['payload'].pluck('id')).to eq(originals.last(20).map(&:id))
    cursor = first_page.dig('meta', 'next_cursor')
    expect(cursor).to be_present

    get url, params: { before: cursor }, headers: headers
    expect(response.parsed_body['payload'].pluck('id')).to eq([originals.first.id])
    expect(response.parsed_body.dig('meta', 'next_cursor')).to be_nil
  end

  it 'fences origin changes after the configuration was attested' do
    add_message(legacy)
    old.channel.update_columns(updated_at: Time.current + 1.second) # Force a different source revision in the fixture.
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['payload']).to eq([])
  end

  it 'refreshes the same approved number after the local proof expires' do
    original = add_message(legacy)
    binding = JrcBrokerInboxBinding.find_by!(account: account, inbox: current)
    stale_health = identity_health.merge(checkedAt: 20.minutes.ago.utc.iso8601)
    binding.update!(connection_state: { origin: stale_health, health: stale_health })
    control = instance_double(JrcBroker::Control)
    allow(JrcBroker::Control).to receive(:new).with(account: account, user: agent, account_user: anything, binding: binding).and_return(control)
    expect(control).to receive(:status).with(deadline: be_a(Float)) do
      JrcBroker::ConnectionHistory.new(binding).observe!(identity_health.stringify_keys)
    end

    get url, headers: headers
    expect(response.parsed_body['payload'].pluck('id')).to eq([original.id])
  end

  it 'keeps stale history unavailable when refreshing the identity fails' do
    add_message(legacy)
    binding = JrcBrokerInboxBinding.find_by!(account: account, inbox: current)
    stale_health = identity_health.merge(checkedAt: 20.minutes.ago.utc.iso8601)
    binding.update!(connection_state: { origin: stale_health, health: stale_health })
    control = instance_double(JrcBroker::Control)
    allow(JrcBroker::Control).to receive(:new).with(account: account, user: agent, account_user: anything, binding: binding).and_return(control)
    expect(control).to receive(:status).with(deadline: be_a(Float))
                                       .and_raise(JrcBroker::Client::Error.new('JRC_BROKER_UNAVAILABLE', status: 503))

    get url, headers: headers
    expect(response.parsed_body['payload']).to eq([])
  end

  it 'reauthorizes the original message on every download' do
    original = add_message(legacy)
    attachment = original.attachments.build(account: account, file_type: :file)
    attachment.file.attach(io: StringIO.new('synthetic attachment'), filename: 'sample.txt', content_type: 'text/plain')
    attachment.save!
    get url, headers: headers
    download = response.parsed_body['payload'].first['attachments'].first.fetch('legacy_download_url')

    get download, headers: headers
    expect(response.body).to eq('synthetic attachment')
    expect(response.headers['Cache-Control']).to include('no-store')

    agent.inbox_members.find_by!(inbox: old).destroy!
    get download, headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'requires a single contact link in the legacy inbox' do
    add_message(legacy)
    create(:contact_inbox, inbox: old, contact: contact, source_id: 'other-unverified-address')
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['payload']).to eq([])
  end

  it 'returns a duplicate reference only for the proven historical copy' do
    original = add_message(legacy, source_id: 'synthetic-provider-id', content: 'repeated text')
    add_message(legacy, source_id: 'different-provider-id', content: 'repeated text')
    copy = add_message(conversation, content: 'repeated text', content_attributes: {
                         jrc_broker_historical: true, jrc_broker_history_account_identity: legacy_history_account_identity,
                         jrc_broker_provider_message_id: original.source_id
                       })
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    refs = response.parsed_body['payload'].find { |message| message['id'] == original.id }.fetch('legacy_duplicate_message_ids')
    expect(refs).to eq([copy.id])
  end

  it 'rejects forged pagination cursors' do
    add_message(legacy)
    get url, params: { before: 'forged-token' }, headers: headers
    expect(response).to have_http_status(:bad_request)
  end
end
