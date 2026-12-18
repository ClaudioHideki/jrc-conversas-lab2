# frozen_string_literal: true

require 'rails_helper'
require 'timeout'

RSpec.describe 'Native recording policy sets keep unit authority and reviewed priorities', type: :request do
  self.use_transactional_tests = false

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Owned synthetic recording policy PostgreSQL required' unless owned
    raise 'Committed recording policy fixtures required' if ApplicationRecord.connection.transaction_open?

    example.run
  end

  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let!(:headers) { actor.create_new_auth_token }
  let(:company) { account.master_companies.create!(name: 'SYNTHETIC recording issuer', relationship_type: 'internal') }
  let(:business) do
    %w[A B].map { |code| account.jrc_crm_business_units.create!(operating_company: company, code: code, name: "SYNTHETIC #{code}") }
  end
  let(:units) do
    business.map do |row|
      JrcContactCenter::Unit.create!(account: account, code: row.code, name: row.name, kind: 'sac',
                                     settings: { issuer_company_id: company.id, business_unit_id: row.id, unrelated: 'preserve' })
    end
  end
  let(:unit) { units.first }
  let(:queues) do
    %w[A B].map { |code| JrcContactCenter::Queue.create!(account: account, unit: unit, code: code, name: "SYNTHETIC queue #{code}") }
  end
  let(:teams) do
    %w[A B].map do |code|
      team = account.teams.create!(name: "SYNTHETIC team #{code}")
      JrcCrm::TeamScope.create!(account: account, team: team, scope: 'BUSINESS_UNIT', company: company, business_unit: business.first)
      JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queues.first)
      team
    end
  end
  let(:key) { JrcContactCenter::RecordingPolicyDraft::KEY }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/unit_recording_policy_drafts" }
  let(:policy) do
    { 'id' => '11111111-1111-4111-8111-111111111111', 'name' => 'SYNTHETIC reviewed policy', 'priority' => 0,
      'active' => true, 'mode' => 'on_demand', 'notice' => 'SYNTHETIC private notice', 'retention_days' => nil,
      'criteria' => criteria, 'whole_unit_confirmed' => true }
  end
  let(:definition) { { 'schema_version' => 3, 'policies' => [policy] } }

  before do
    account.enable_features!('jrc_contact_center', 'audit_logs', 'custom_roles')
    member.update!(custom_role: create(:custom_role, account: account,
                                                     permissions: %w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_audit]))
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: company,
                                                business_unit: business.first, active: true, structure_managed: true)
  end

  def path
    "#{base}/#{unit.id}"
  end

  def criteria
    JrcContactCenter::RecordingPolicyCriteria::CATEGORIES.index_with { [] }
  end

  def input(value = definition)
    { recording_policy_draft: value, expected_revision: JrcContactCenter::ConfigurationRevision.token(unit.reload) }
  end

  def review(value = definition, **extra)
    payload = input(value).merge(extra)
    post "#{path}/review", headers: headers, params: payload, as: :json
    payload.merge(expected_context: response.parsed_body['expected_context'])
  end

  def selected_policy(id:, priority:, **selected)
    policy.merge('id' => id, 'priority' => priority, 'criteria' => criteria.merge(selected.transform_keys(&:to_s)),
                 'whole_unit_confirmed' => selected.values.all?(&:empty?))
  end

  it 'reviews local policy selection without writes, audits, defaults or provider commands' do
    before = [unit.reload.settings.deep_dup, Audited.audit_class.where(auditable: unit).count]
    review(definition, preview_queue_id: queues.first.id.to_s)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('persisted' => false, 'applied' => false, 'provider_state' => 'not_verified')
    expect(response.parsed_body.fetch('selection')).to include('selected_policy_id' => policy.fetch('id'), 'priority' => 0)
    expect(response.parsed_body.fetch('summary')).to include('priority_order' => 'lower_first', 'priority_ties' => 'blocked',
                                                             'between_categories' => 'AND', 'within_category' => 'OR')
    expect([unit.reload.settings, Audited.audit_class.where(auditable: unit).count]).to eq(before)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'saves and reloads the exact reviewed definition in existing unit storage and redacts notices from native audit' do
    payload = review
    expect(response).to have_http_status(:ok)
    reviewed = response.parsed_body.fetch('draft')
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('draft')).to eq(reviewed)
    expect(unit.reload.settings).to include('unrelated' => 'preserve', key => reviewed)
    get path, headers: headers
    expect([response.parsed_body.slice('draft', 'criteria_state'), response.headers['Cache-Control']])
      .to eq([{ 'draft' => reviewed, 'criteria_state' => 'current' }, 'private, no-store'])
    audit = Audited.audit_class.where(auditable: unit, action: 'update').last
    snapshot = audit.audited_changes.dig('attributes', 1, 'settings', key)
    expect(snapshot.fetch('policies').sole).to include('priority' => 0, 'notice_sha256' => Digest::SHA256.hexdigest(policy.fetch('notice')))
    expect([audit.audited_changes.to_json.include?(policy.fetch('notice')), JrcContactCenter::Command.where(account: account).count])
      .to eq([false, 0])
  end

  it 'requires review and rejects a changed policy, reused token or stale native revision without a write' do
    patch path, headers: headers, params: input, as: :json
    expect(response).to have_http_status(:precondition_required)
    payload = review
    modified = definition.deep_dup
    modified.fetch('policies').first['priority'] = -1
    patch path, headers: headers, params: payload.merge(recording_policy_draft: modified), as: :json
    expect(response).to have_http_status(:conflict)
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    count = Audited.audit_class.where(auditable: unit).count
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:conflict)
    expect(Audited.audit_class.where(auditable: unit).count).to eq(count)
  end

  it 'selects the lowest numeric priority and allows equal priorities only for disjoint authorized queue matches' do
    first = selected_policy(id: policy.fetch('id'), priority: 2, queue_ids: [queues.first.id.to_s])
    second = selected_policy(id: '22222222-2222-4222-8222-222222222222', priority: 2, queue_ids: [queues.last.id.to_s])
    rows = [first, second, policy.merge('id' => '33333333-3333-4333-8333-333333333333', 'priority' => 10)]
    review(definition.merge('policies' => rows), preview_queue_id: queues.last.id.to_s)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('selection')).to include('selected_policy_id' => second.fetch('id'), 'priority' => 2)
    rows.last['priority'] = -1
    review(definition.merge('policies' => rows), preview_queue_id: queues.last.id.to_s)
    expect(response.parsed_body.fetch('selection')).to include('selected_policy_id' => rows.last.fetch('id'), 'priority' => -1)
  end

  it 'blocks tied policies for different teams that can both match the same current queue' do
    rows = teams.each_with_index.map do |team, index|
      selected_policy(id: "#{index + 1}1111111-1111-4111-8111-111111111111", priority: 1, team_ids: [team.id.to_s])
    end
    review(definition.merge('policies' => rows))
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('recording_policy_priority_conflict')
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'combines queue and team categories with AND, and keeps multiple queues inside the same category as OR' do
    row = selected_policy(id: policy.fetch('id'), priority: 1, queue_ids: queues.map { |queue| queue.id.to_s }, team_ids: [teams.first.id.to_s])
    candidate = definition.merge('policies' => [row])
    review(candidate, preview_queue_id: queues.first.id.to_s)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('selection').fetch('selected_policy_id')).to eq(row.fetch('id'))
    review(candidate, preview_queue_id: queues.last.id.to_s)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('selection').fetch('selected_policy_id')).to be_nil
  end

  it 'revalidates queue-team references between review and save instead of accepting a stale context' do
    row = selected_policy(id: policy.fetch('id'), priority: 1, team_ids: [teams.first.id.to_s])
    payload = review(definition.merge('policies' => [row]))
    expect(response).to have_http_status(:ok)
    JrcContactCenter::TeamQueueLink.create!(account: account, team: teams.first, queue: queues.last)
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:conflict)
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'rejects foreign queue, team, preview and corporate unit selectors without disclosing their names' do
    hidden = JrcContactCenter::Queue.create!(account: account, unit: units.last, code: 'HIDDEN', name: 'SYNTHETIC secret')
    row = selected_policy(id: policy.fetch('id'), priority: 1, queue_ids: [hidden.id.to_s])
    review(definition.merge('policies' => [row]))
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden.name)
    review(definition, preview_queue_id: hidden.id.to_s)
    expect(response).to have_http_status(:not_found)
    foreign = create(:team, account: create(:account))
    row = selected_policy(id: policy.fetch('id'), priority: 1, team_ids: [foreign.id.to_s])
    review(definition.merge('policies' => [row]))
    expect(response).to have_http_status(:not_found)
    post "#{base}/#{units.last.id}/review", headers: headers, params: input, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'reauthorizes current individual rights at every read, review and save without administrator fallback' do
    payload = review
    member.custom_role.update!(permissions: %w[jrc_contact_center_view])
    get path, headers: headers
    expect(response).to have_http_status(:unauthorized)
    post "#{path}/review", headers: headers, params: input, as: :json
    expect(response).to have_http_status(:unauthorized)
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(unit.reload.settings).not_to have_key(key)
  end

  %w[ivr_ids extension_ids call_types].each do |category|
    it "blocks #{category} until an authorized native provider catalog contract exists" do
      row = policy.merge('criteria' => criteria.merge(category => ['SYNTHETIC-UNVERIFIED']), 'whole_unit_confirmed' => false)
      review(definition.merge('policies' => [row]))
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.fetch('error')).to eq('recording_policy_catalog_unavailable')
      expect(unit.reload.settings).not_to have_key(key)
    end
  end

  it 'requires whole-unit confirmation and never silently downgrades an existing schema-three set' do
    review(definition.merge('policies' => [policy.merge('whole_unit_confirmed' => false)]))
    expect(response).to have_http_status(:unprocessable_entity)
    payload = review
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    legacy = { mode: 'automatic', queue_scope: 'unit', queue_ids: [], notice: '', retention_days: nil, whole_unit_confirmed: true }
    patch path, headers: headers, params: input(legacy), as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('recording_policy_downgrade_blocked')
  end

  it 'rejects malformed values and scope overrides without raising a server error' do
    [false, [], nil].each do |value|
      patch path, headers: headers, params: input(value).merge(expected_context: false), as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
    post "#{path}/review", headers: headers, params: input.merge(account_id: account.id), as: :json
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'lists only native team references linked to the authorized unit, with bounded search and pagination' do
    teams
    hidden = account.teams.create!(name: 'SYNTHETIC other unit')
    queue = JrcContactCenter::Queue.create!(account: account, unit: units.last, code: 'HIDDEN', name: 'SYNTHETIC hidden')
    JrcContactCenter::TeamQueueLink.create!(account: account, team: hidden, queue: queue)
    get "#{path}/criteria", headers: headers, params: { category: 'team_ids', q: 'team A', page: '1' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([teams.first.id.to_s])
    expect(response.parsed_body.fetch('items').sole).to include('eligible' => true, 'unit_id' => unit.id.to_s)
    expect(response.body).not_to include(hidden.name)
    get "#{path}/criteria", headers: headers, params: { category: 'team_ids', page: '2' }
    expect(response.parsed_body.fetch('items')).to eq([])
    get "#{path}/criteria", headers: headers, params: { category: 'ivr_ids' }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'keeps batch eligibility equivalent to the native per-queue decision without importing another unit' do
    scope = JrcContactCenter::TeamQueueScope.new(account: account, team: teams.first)
    queues.last.update!(active_from: 1.hour.from_now)
    allowed = scope.eligible_queue_ids(JrcContactCenter::Queue.where(account: account), unit: unit)
    expected = queues.select { |queue| scope.reason(queue.reload).nil? }.map(&:id).sort
    expect(allowed).to eq(expected)
    expect(allowed).to eq([queues.first.id])
    foreign = JrcContactCenter::Queue.create!(account: account, unit: units.last, code: 'BATCH-HIDDEN', name: 'SYNTHETIC hidden')
    expect(scope.eligible_queue_ids(JrcContactCenter::Queue.where(account: account), unit: unit)).not_to include(foreign.id)
    unit.update!(status: 'inactive')
    expect(scope.eligible_queue_ids(JrcContactCenter::Queue.where(account: account), unit: unit)).to eq([])
  end

  def reviewed_session(user, values)
    session = ActionDispatch::Integration::Session.new(Rails.application)
    token = user.create_new_auth_token
    payload = input(values)
    session.post "#{path}/review", headers: token, params: payload, as: :json
    expect(session.response.status).to eq(200)
    [token, payload.merge(expected_context: session.response.parsed_body.fetch('expected_context'))]
  end

  def second_operator
    user = create(:user, :contact_center_eligible, account: account)
    account.account_users.find_by!(user: user).update!(custom_role: member.custom_role)
    account.jrc_crm_user_business_units.create!(user: user, scope: 'BUSINESS_UNIT', company: company,
                                                business_unit: business.first, active: true, structure_managed: true)
    user
  end

  def policy_worker(url, prepared, state)
    Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        state[:ready] << connection.raw_connection.backend_pid
        session = ActionDispatch::Integration::Session.new(Rails.application)
        session.patch url, headers: prepared.first, params: prepared.last, as: :json
        state[:results] << [session.response.status, session.response.parsed_body]
      end
    rescue StandardError => e
      state[:results] << e
    end
  end

  def wait_for_policy(state)
    pid = Timeout.timeout(8) { state[:ready].pop }
    blockers = [ApplicationRecord.connection.raw_connection.backend_pid, *state[:pids]].map { |value| Integer(value) }.join(',')
    sql = "SELECT pg_blocking_pids(#{Integer(pid)}) && ARRAY[#{blockers}]::integer[]"
    Timeout.timeout(8) do
      ApplicationRecord.connection.uncached { sleep 0.02 until ApplicationRecord.connection.select_value(sql) }
    end
    state[:pids] << pid
  end

  def race_policies(prepared)
    url = path
    state = { ready: Queue.new, results: Queue.new, pids: [] }
    workers = []
    account.with_lock do
      prepared.each do |value|
        workers << policy_worker(url, value, state)
        wait_for_policy(state)
      end
      yield if block_given?
    end
    finish_policy_workers!(workers)
    [Array.new(workers.length) { Timeout.timeout(8) { state[:results].pop } }, state[:pids]]
  ensure
    finish_policy_workers!(workers || [])
  end

  def finish_policy_workers!(workers)
    workers.each { |worker| worker.join(20) }
    raise 'Native recording policy worker did not finish safely' if workers.any?(&:alive?)
  end

  it 'serializes two actual authenticated PostgreSQL writers into one reviewed save and one stale rejection' do
    prepared = [reviewed_session(actor, definition), reviewed_session(second_operator, definition)]
    before = Audited.audit_class.where(auditable: unit, action: 'update').count
    results, pids = race_policies(prepared)
    expect(results).to all(be_a(Array))
    expect(results.map(&:first).sort).to eq([200, 409])
    expect(pids.uniq.length).to eq(2)
    expect(pids).not_to include(ApplicationRecord.connection.raw_connection.backend_pid)
    expect(Audited.audit_class.where(auditable: unit, action: 'update').count).to eq(before + 1)
    expect(unit.reload.settings.fetch(key).fetch('policies').sole.fetch('id')).to eq(policy.fetch('id'))
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'reauthorizes an actually blocked PostgreSQL writer after eligibility revocation without a policy or unit audit' do
    prepared = reviewed_session(actor, definition)
    before = Audited.audit_class.where(auditable: unit).count
    results, = race_policies([prepared]) do
      JrcContactCenter::AccessGrant.find_by!(account_user: member).update!(eligible: false)
    end
    expect(results.sole).to be_a(Array)
    expect(results.sole.first).to eq(401)
    expect(Audited.audit_class.where(auditable: unit).count).to eq(before)
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'revalidates current native team references after an actually blocked PostgreSQL writer resumes' do
    row = selected_policy(id: policy.fetch('id'), priority: 1, team_ids: [teams.first.id.to_s])
    prepared = reviewed_session(actor, definition.merge('policies' => [row]))
    before = Audited.audit_class.where(auditable: unit).count
    results, = race_policies([prepared]) do
      JrcContactCenter::TeamQueueLink.create!(account: account, team: teams.first, queue: queues.last)
    end
    expect(results.sole).to be_a(Array)
    expect(results.sole.first).to eq(409)
    expect(Audited.audit_class.where(auditable: unit).count).to eq(before)
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'revalidates client directory permission after a real blocked PostgreSQL writer resumes' do
    account.enable_features!('jrc_customer_master')
    member.custom_role.update!(permissions: member.custom_role.permissions + ['contact_manage'])
    client = account.master_companies.create!(name: 'SYNTHETIC concurrency client', relationship_type: 'customer')
    value = { 'schema_version' => 4, 'policies' => [
      policy.merge('criteria' => criteria.merge('company_ids' => [client.id.to_s]), 'whole_unit_confirmed' => false)
    ] }
    prepared = reviewed_session(actor, value)
    before = Audited.audit_class.where(auditable: unit).count
    results, = race_policies([prepared]) do
      member.custom_role.update!(permissions: member.custom_role.permissions - ['contact_manage'])
    end
    expect(results.sole).to be_a(Array)
    expect(results.sole.first).to eq(401)
    expect(Audited.audit_class.where(auditable: unit).count).to eq(before)
    expect(unit.reload.settings).not_to have_key(key)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end
end
