require 'rails_helper'
require 'timeout'

RSpec.describe 'Native configuration review concurrency and fresh authority', :approval_core do
  self.use_transactional_tests = false

  let(:scope) { approval_scope }
  let(:account) { scope.fetch(:account) }
  let(:actor) do
    approval_actor(scope, permissions: JrcApprovals::Authorization::PERMISSIONS +
      %w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_audit])
  end
  let(:unit) do
    JrcContactCenter::Unit.create!(account: account, code: 'CONCURRENT', name: 'SYNTHETIC concurrent review', kind: 'sac',
                                   settings: { issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id })
  end
  let(:audits) do
    Audited.audit_class.where(associated: account, auditable: unit, comment: JrcContactCenter::ConfigurationAudit::COMMENT)
  end
  let(:audit) { audits.order(:id).last! }
  let(:input) do
    preview = JrcContactCenter::ConfigurationReview.new(account: account, member: actor, audit_id: audit.id).preview
    { 'expected_context' => preview.fetch('expected_context'), 'impact_confirmed' => true,
      'justification' => 'SYNTHETIC reviewed concurrent source', 'request_key' => SecureRandom.uuid }
  end

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Owned native configuration review concurrency database required' unless owned
    raise 'Committed native configuration fixtures required' if ApplicationRecord.connection.transaction_open?

    example.run
  end

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    JrcContactCenter::AccessGrant.create!(account: account, account_user: actor, eligible: true)
    unit
    input
  end

  def review_worker(state)
    ids = [account.id, actor.id, audit.id]
    attributes = input.deep_dup
    Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        state[:ready] << connection.raw_connection.backend_pid
        result = execute_review(ids, attributes)
        state[:results] << result
      end
    rescue StandardError => e
      state[:results] << e
    end
  end

  def execute_review(ids, attributes)
    owner = Account.find(ids[0])
    member = owner.account_users.find(ids[1])
    JrcContactCenter::ConfigurationReview.new(account: owner, member: member, audit_id: ids[2]).create(attributes)
  end

  def wait_for_review_lock(state)
    pid = Timeout.timeout(8) { state[:ready].pop }
    # The first worker waits on the observer. Later waiters may wait on that
    # first tuple-lock owner, which is still blocked by the held Account lock.
    blockers = [ApplicationRecord.connection.raw_connection.backend_pid, *state.fetch(:pids)].map { |value| Integer(value) }.join(',')
    sql = "SELECT pg_blocking_pids(#{Integer(pid)}) && ARRAY[#{blockers}]::integer[]"
    Timeout.timeout(8) do
      ApplicationRecord.connection.uncached { sleep 0.02 until ApplicationRecord.connection.select_value(sql) }
    end
    state[:pids] << pid
  end

  def review_results(workers, state)
    workers.each do |worker|
      worker.join(20)
      raise 'Synthetic configuration review worker remained active' if worker.alive?
    end
    Array.new(workers.length) { Timeout.timeout(8) { state[:results].pop } }
  end

  it 'serializes the same reviewed nonce into one native audit across distinct PostgreSQL workers' do
    state = { ready: Queue.new, results: Queue.new, pids: [] }
    workers = []
    before = audits.count
    account.with_lock do
      2.times do
        workers << review_worker(state)
        wait_for_review_lock(state)
      end
    end
    results = review_results(workers, state)
    expect(results).to all(be_a(Hash))
    expect(results.map { |value| value.fetch('review_audit_id') }.uniq.length).to eq(1)
    expect(results.map { |value| value.fetch('replayed') }.sort_by(&:to_s)).to eq([false, true])
    expect(state[:pids].uniq.length).to eq(2)
    expect(state[:pids]).not_to include(ApplicationRecord.connection.raw_connection.backend_pid)
    expect(audits.count).to eq(before + 1)
    expect(JrcApprovals::Request.where(account: account)).to be_empty
  end

  it 'revalidates a revoked configuration permission after an actual blocked PostgreSQL worker resumes' do
    state = { ready: Queue.new, results: Queue.new, pids: [] }
    workers = []
    before = audits.count
    account.with_lock do
      workers << review_worker(state)
      wait_for_review_lock(state)
      actor.custom_role.update!(permissions: actor.custom_role.permissions - ['jrc_contact_center_configure'])
    end
    result = review_results(workers, state).sole
    expect(result.class.name).to eq('Pundit::NotAuthorizedError')
    expect(audits.count).to eq(before)
    expect(JrcApprovals::Request.where(account: account)).to be_empty
  end

  it 'rejects lost corporate coverage after an actual blocked PostgreSQL worker resumes' do
    state = { ready: Queue.new, results: Queue.new, pids: [] }
    workers = []
    before = audits.count
    account.with_lock do
      workers << review_worker(state)
      wait_for_review_lock(state)
      JrcCrm::UserBusinessUnit.where(account: account, user: actor.user).find_each { |grant| grant.update!(active: false) }
    end
    result = review_results(workers, state).sole
    expect(result.class.name).to eq('ActiveRecord::RecordNotFound')
    expect(audits.count).to eq(before)
    expect(JrcApprovals::Request.where(account: account)).to be_empty
  end
end
