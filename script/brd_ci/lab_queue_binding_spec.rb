require 'rails_helper'
require 'timeout'

RSpec.describe 'Queue audio uses real committed native account serialization', type: :request do
  self.use_transactional_tests = false
  include_context 'with a local IVR audio reference'

  let(:workers) { [] }
  let(:arrived) { Queue.new }
  let(:release) { Queue.new }
  let(:results) { Queue.new }
  let(:record) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SYNTHETIC-RACE', name: 'SYNTHETIC concurrent queue') }
  let(:payload) do
    audio_proof
    { 'unit_id' => unit.id.to_s, 'queue_id' => record.id.to_s,
      'queue_revision' => JrcContactCenter::ConfigurationRevision.token(record.reload), 'idempotency_key' => SecureRandom.uuid,
      'reviewed' => true, 'status' => 'linked', 'audio_reference' => audio_reference_for(audio_version) }
  end

  before do
    config = ActiveRecord::Base.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            ENV['GITHUB_REPOSITORY'] == 'ClaudioHideki/jrc-conversas-lab2' &&
            ENV['GITHUB_REF_NAME'] == 'codex/brd-hml-2d9016d96' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            config.configuration_hash[:host] == '127.0.0.1' && config.database == 'jrc_sd_bc_portal_concurrency_20261025_test'
    raise 'Exclusive committed queue audio database required' unless owned && !ActiveRecord::Base.connection.transaction_open?
  end

  after do
    2.times { release << true }
    workers.each { |worker| worker.join(20) }
    raise 'Owned queue audio worker still active' if workers.any?(&:alive?)
  end

  def current_context(identifiers)
    { account: Account.find(identifiers[:account]), user: User.find(identifiers[:user]),
      account_user: AccountUser.find(identifiers[:account_user]) }
  end

  def dispatch(input, identifiers)
    workers << Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do |connection|
        context = current_context(identifiers)
        service = JrcContactCenter::QueueAudioBindings.new(context: context, unit_id: input.fetch('unit_id'))
        arrived << connection.raw_connection.backend_pid
        Timeout.timeout(15) { release.pop }
        results << service.save!(input.deep_dup)
      end
    rescue StandardError => e
      results << e
    end
  end

  def observe_waiters(pids)
    Timeout.timeout(8) do
      loop do
        ApplicationRecord.connection.execute('SELECT pg_stat_clear_snapshot()')
        rows = ApplicationRecord.connection.select_rows(
          "SELECT pid, pg_blocking_pids(pid) FROM pg_stat_activity WHERE pid IN (#{pids.map { |pid| Integer(pid) }.join(',')}) " \
          "AND wait_event_type = 'Lock' AND query ILIKE '%accounts%'"
        )
        return rows if rows.length == pids.length

        sleep 0.02
      end
    end
  end

  def identifiers
    { account: account.id, user: actor.id, account_user: member.id }
  end

  it 'commits one reviewed binding and one audit for two simultaneous identical native intents' do
    input = payload
    ids = identifiers
    pids = nil
    waits = nil
    owner_pid = ApplicationRecord.connection.raw_connection.backend_pid
    Account.find(account.id).with_lock do
      2.times { dispatch(input, ids) }
      pids = Timeout.timeout(10) { Array.new(2) { arrived.pop } }
      2.times { release << true }
      waits = observe_waiters(pids)
    end
    outcomes = Timeout.timeout(25) { Array.new(2) { results.pop } }
    expect(pids.uniq.length).to eq(2)
    expect(pids).not_to include(owner_pid)
    expect(outcomes).to all(be_a(Hash))
    expect(outcomes.map { |row| row.fetch('binding').fetch('id') }.uniq).to eq([input.fetch('idempotency_key')])
    expect(Audited.audit_class.where(auditable: record, action: 'update').count).to eq(1)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
    File.write('/tmp/queue-audio-race-idempotency.json', {
      product_sha: ENV.fetch('PRODUCT_SHA'), owner_backend_pid: owner_pid, worker_backend_pids: pids,
      observed_native_waiters: waits, unique_native_writes: 1, synthetic: true, external_operation: false
    }.to_json)
  end

  it 'reauthorizes a queued native write after committed profile withdrawal under the actual Account mutex' do
    input = payload
    ids = identifiers
    pid = nil
    waits = nil
    owner_pid = ApplicationRecord.connection.raw_connection.backend_pid
    Account.find(account.id).with_lock do
      dispatch(input, ids)
      pid = Timeout.timeout(10) { arrived.pop }
      release << true
      waits = observe_waiters([pid])
      member.custom_role.update!(permissions: ['jrc_contact_center_view'])
    end
    outcome = Timeout.timeout(25) { results.pop }
    expect(outcome.class.name).to eq('Pundit::NotAuthorizedError')
    expect(pid).not_to eq(owner_pid)
    expect(record.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
    expect(Audited.audit_class.where(auditable: record, action: 'update')).to be_empty
    expect(audio_version.reload.blob.download).to eq(bytes)
    File.write('/tmp/queue-audio-race-revocation.json', {
      product_sha: ENV.fetch('PRODUCT_SHA'), owner_backend_pid: owner_pid, worker_backend_pids: [pid],
      observed_native_waiters: waits, unique_native_writes: 0, synthetic: true, external_operation: false
    }.to_json)
  end
end
