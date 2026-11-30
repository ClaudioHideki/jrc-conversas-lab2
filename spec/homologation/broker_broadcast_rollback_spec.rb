require 'rails_helper'
require 'open3'

RSpec.describe 'Broker conversation broadcasts across a Sidekiq rollback' do
  previous_sha = '6bc4402dcc2b3a41357c41f539385b741ca469e0'
  let(:account) { create(:account) }
  let(:inbox) { create(:channel_api, account: account).inbox }
  let(:owner) { create(:user, account: account) }
  let(:reader) { create(:user, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, assignee: owner) }
  let(:tokens) { [owner.pubsub_token, reader.pubsub_token] }
  let(:payload) { { account_id: account.id, conversation_id: conversation.display_id } }

  around { |example| with_modified_env(JRC_BROKER_ENABLED: 'true') { example.run } }

  before do
    account.enable_features!('jrc_broker')
    JrcBrokerIntegration.create!(account: account, broker_origin: 'https://broker.example.test', organization_id: SecureRandom.uuid,
                                 destination_revision: 1, encrypted_control_key: 'disposable-fixture')
    JrcBrokerInboxBinding.create!(account: account, inbox: inbox, integration_id: SecureRandom.uuid, instance_id: SecureRandom.uuid)
    [owner, reader].each { |user| create(:inbox_member, inbox: inbox, user: user) }
    account.update!(custom_attributes: { 'jrc_human_assignment' => { 'connections' => { inbox.id.to_s => { 'visibility' => 'assigned_only' } } } })

    runtime = Module.new
    stub_const('PreviousBroadcastRuntime', runtime)
    runtime.const_set(:Conversations, Module.new)
    %w[app/services/conversations/event_visibility.rb app/jobs/action_cable_broadcast_job.rb].each do |path|
      source, status = Open3.capture2('git', 'show', "#{previous_sha}:#{path}", chdir: Rails.root.to_s)
      raise "Missing rollback source #{previous_sha}:#{path}" unless status.success?

      runtime.module_eval(source, path, 1)
    end
    allow(ActionCable.server).to receive(:broadcast)
  end

  def queued_event
    job = ActionCableListener.instance.send(:broadcast, account, tokens, 'message.created', payload)
    JSON.parse(JSON.generate(job.serialize))
  end

  def consume(worker_class, job_data)
    worker = worker_class.new
    worker.deserialize(job_data)
    worker.perform_now
  end

  it 'lets the deployed worker consume a new job and deliver only the previous audience once' do
    job = queued_event
    expect(job.fetch('arguments').length).to eq(3)
    expect(job.fetch('arguments').first).to contain_exactly(owner.pubsub_token)
    consume(PreviousBroadcastRuntime::ActionCableBroadcastJob, job)
    expect(ActionCable.server).to have_received(:broadcast).with(owner.pubsub_token, anything).once
    expect(ActionCable.server).not_to have_received(:broadcast).with(reader.pubsub_token, anything)
  end

  it 'lets the new worker consume a deployed-format job without adding recipients or duplicating its event' do
    previous = PreviousBroadcastRuntime::ActionCableBroadcastJob.new([owner.pubsub_token], 'message.created', payload)
    consume(ActionCableBroadcastJob, JSON.parse(JSON.generate(previous.serialize)))
    expect(ActionCable.server).to have_received(:broadcast).with(owner.pubsub_token, anything).once
    expect(ActionCable.server).not_to have_received(:broadcast).with(reader.pubsub_token, anything)
  end

  it 'rechecks supplemental recipients at execution and keeps queue metadata out of each event' do
    consume(ActionCableBroadcastJob, queued_event)
    expected = { event: 'message.created', data: payload }
    expect(ActionCable.server).to have_received(:broadcast).with(reader.pubsub_token, expected).once
    pending = queued_event
    inbox.inbox_members.find_by!(user_id: reader.id).destroy!
    consume(ActionCableBroadcastJob, pending)
    expect(ActionCable.server).to have_received(:broadcast).with(reader.pubsub_token, anything).once
    expect(ActionCable.server).to have_received(:broadcast).with(owner.pubsub_token, expected).twice
  end
end
