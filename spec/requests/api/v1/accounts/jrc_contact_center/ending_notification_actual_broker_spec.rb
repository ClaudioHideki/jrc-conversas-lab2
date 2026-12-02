require 'rails_helper'
require 'timeout'
require 'sidekiq/api'
require 'sidekiq/testing'

# Actual owned process/Redis/PostgreSQL proof. Technical synthetic origins
# are separate from public editor and external-channel acceptance.
RSpec.describe 'Actual owned native ending notification Sidekiq delivery' do
  self.use_transactional_tests = false
  include_context 'with an owned native ending notification effect'

  let(:broker_nonce) { SecureRandom.hex(12) }
  let(:broker_state) { { nonce: broker_nonce, pid: nil, queue: nil, log: nil } }

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Owned disposable actual typed broker required' unless owned && !ApplicationRecord.connection.transaction_open?

    previous_adapter = JrcContactCenter::EndingNotificationJob.queue_adapter
    previous_test_adapter = JrcContactCenter::EndingNotificationJob._test_adapter
    previous_queue = JrcContactCenter::EndingNotificationJob.queue_name
    JrcContactCenter::EndingNotificationJob.queue_as "jrc_cc_notification_native_#{broker_nonce}"
    broker_state[:queue] = JrcContactCenter::EndingNotificationJob.new.queue_name
    Sidekiq::Testing.disable! { example.run }
  ensure
    begin
      stop_owned_worker
    ensure
      JrcContactCenter::EndingNotificationJob.queue_name = previous_queue if previous_queue
      if previous_adapter
        JrcContactCenter::EndingNotificationJob.queue_adapter = previous_adapter
        JrcContactCenter::EndingNotificationJob.enable_test_adapter(previous_test_adapter)
      end
    end
  end

  before do
    job = JrcContactCenter::EndingNotificationJob
    job.disable_test_adapter
    job.queue_adapter = :sidekiq
    raise 'Actual owned typed Sidekiq adapter required' unless job.queue_adapter.is_a?(ActiveJob::QueueAdapters::SidekiqAdapter)

    account.update!(custom_attributes: account.custom_attributes.merge('jrc_cc_owned_typed_broker_nonce' => broker_nonce))
  end

  def run_owned_worker
    queue = Sidekiq::Queue.new(broker_state.fetch(:queue))
    ids = queue.map(&:jid)
    raise 'Actual Redis delivery required before worker starts' if ids.empty?

    spawn_owned_worker
    wait_for_real_worker(ids)
  end

  def spawn_owned_worker
    broker_state[:log] = File.open("/tmp/jrc-cc-notification-worker-#{broker_nonce}.private", 'wx')
    options = { chdir: Rails.root.to_s, out: broker_state[:log], err: [:child, :out], pgroup: true }
    environment = { 'RAILS_ENV' => 'test', 'JRC_CC_BROKER_NONCE' => broker_nonce,
                    'JRC_CC_BROKER_QUEUE' => broker_state.fetch(:queue), 'JRC_CC_BROKER_ACCOUNT_ID' => account.id.to_s }
    broker_state[:pid] = Process.spawn(environment, 'bundle', 'exec', 'ruby',
                                       'spec/integration/jrc_contact_center/owned_ending_notification_worker_boot.rb',
                                       '-e', 'test', '-q', broker_state.fetch(:queue), '-c', '2', **options)
  end

  def wait_for_real_worker(ids)
    client = Redis.new(url: ENV.fetch('REDIS_URL'))
    Timeout.timeout(90) do
      loop do
        require_owned_worker_alive!
        raise 'Unexpected retry in owned worker' if Sidekiq::RetrySet.new.any? { |row| row.queue == broker_state.fetch(:queue) }

        rows = client.hgetall("jrc_cc_notification_broker:#{broker_nonce}:acks")
        return rows.values.map { |raw| JSON.parse(raw) } if rows.keys.sort == ids.sort

        sleep 0.1
      end
    end
  end

  def require_owned_worker_alive!
    return unless Process.waitpid(broker_state.fetch(:pid), Process::WNOHANG)

    broker_state[:pid] = nil
    raise 'Owned worker exited before receipts'
  end

  def stop_owned_worker
    pid = broker_state.delete(:pid)
    return unless pid
    return if Process.waitpid(pid, Process::WNOHANG)

    Process.kill('TERM', pid)
    Timeout.timeout(30) { Process.waitpid(pid) }
  ensure
    broker_state[:log]&.close
    preserve_worker_log
  end

  def preserve_worker_log
    source = "/tmp/jrc-cc-notification-worker-#{broker_nonce}.private"
    return unless File.file?(source)

    safe = File.readlines(source).map do |line|
      line.match?(/password|secret|access[ _-]?token|authorization|set-cookie/i) ? "[filtered sensitive worker log line]\n" : line
    end
    File.write("/tmp/call-center-ending-notification-broker-#{broker_nonce}.log", safe.join)
  end

  def verify_worker_receipts(rows, delivery)
    boot = Rails.root.join('spec/integration/jrc_contact_center/owned_ending_notification_worker_boot.rb')
    expected = { 'account_id' => account.id, 'delivery_id' => delivery.id, 'worker_pid' => broker_state.fetch(:pid),
                 'source_sha' => ENV.fetch('GITHUB_SHA'), 'witness_sha256' => Digest::SHA256.file(boot).hexdigest,
                 'database' => 'corporate_gratuity_disposable', 'redis_database' => 15 }
    expect(rows).to all(include(expected))
    verify_worker_postgres_receipts(rows)
  end

  def verify_worker_postgres_receipts(rows)
    backends = rows.map { |row| row.fetch('postgres_backend_pid') }
    expect(backends).to all(be_positive)
    expect(backends).not_to include(ApplicationRecord.connection.raw_connection.backend_pid)
  end

  def preserve_notification_broker_proof(rows, mode)
    raise 'Owned notification queue not drained' unless Sidekiq::Queue.new(broker_state.fetch(:queue)).size.zero?

    require_owned_worker_alive!
    verify_producer_redis!

    proof = { source_sha: ENV.fetch('GITHUB_SHA'), synthetic: true, mode: mode, account_id: account.id,
              delivery_id: delivery.id, execution_id: delivery.execution_id, state: delivery.reload.state,
              result_code: delivery.result_code, attempt_count: delivery.attempt_count,
              native_successes: JrcContactCenter::EndingDestinationExecution.where(account: account).count,
              native_tasks: JrcProjects::Task.where(account: account).count,
              native_notices: Notification.where(account: account, notification_type: :contact_center_ending_action).count,
              worker_pid: broker_state.fetch(:pid), worker_receipts: rows,
              producer_backend_pid: ApplicationRecord.connection.raw_connection.backend_pid,
              actual_database: ApplicationRecord.connection.current_database, actual_redis_database: 15,
              healthy_worker_before_owned_shutdown: true, owned_queue_empty_after_worker: true,
              external_channel_or_whole_Part1_homologation: false }
    File.write("/tmp/call-center-ending-notification-broker-#{broker_nonce}.json", JSON.pretty_generate(proof))
  end

  def verify_producer_redis!
    identity = Sidekiq.redis { |client| client.call('CLIENT', 'INFO') }
    raise 'Unexpected producer Redis database' unless identity.split.include?('db=15')
  end

  it 'dequeues duplicate real Redis deliveries into one inbox effect and one durable receipt without rerunning the native target' do
    row = delivery
    JrcContactCenter::EndingNotificationJob.set(queue: broker_state.fetch(:queue)).perform_later(account.id, row.id)
    rows = run_owned_worker
    verify_worker_receipts(rows, row)
    expect(rows.length).to eq(2)
    expect([row.reload.state, row.attempt_count]).to eq(['delivered', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action).sole.user_id).to eq(recipient_user.id)
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(JrcContactCenter::EndingDestinationExecution.where(account: account).count).to eq(1)
    expect(Audited.audit_class.where(auditable: row).count).to eq(1)
    preserve_notification_broker_proof(rows, 'duplicate_native_notification')
  end

  it 'refuses withdrawn recipient permissions after actual enqueue and preserves the previously successful native destination' do
    row = delivery
    recipient.update!(jrc_projects_enabled: false)
    rows = run_owned_worker
    verify_worker_receipts(rows, row)
    expect(rows.length).to eq(1)
    expect([row.reload.state, row.result_code, row.attempt_count]).to eq(['blocked', 'authorization_denied', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
    preserve_notification_broker_proof(rows, 'revoked_native_recipient')
  end
end
