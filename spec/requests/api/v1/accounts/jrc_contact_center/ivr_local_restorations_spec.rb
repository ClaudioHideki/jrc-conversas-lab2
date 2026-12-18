require 'rails_helper'
require 'timeout'

RSpec.describe 'Authenticated local IVR restoration preparation', type: :request do
  self.use_transactional_tests = false

  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, code: 'RESTORE', name: 'SYNTHETIC local unit', kind: 'sac') }
  let(:context) { { account: account, account_user: member, user: actor } }
  let(:definition) { { 'schema_version' => 1, 'start' => 'end', 'nodes' => [{ 'id' => 'end', 'type' => 'end' }] } }
  let(:source) { write_revision('SYNTHETIC source', 0, definition).fetch(:version) }
  let(:draft) { source.ivr_draft }
  let(:url) { "/api/v1/accounts/#{account.id}/jrc_contact_center/ivr_drafts/#{draft.id}/local_restoration" }
  let(:body) do
    { source_revision: 1, source_sha256: source.integrity_sha256, expected_revision: 2,
      request_id: SecureRandom.uuid, justification: 'SYNTHETIC explicit local restoration review' }
  end

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Owned synthetic local restoration PostgreSQL required' unless owned
    raise 'Committed local restoration fixtures required' if ApplicationRecord.connection.transaction_open?

    example.run
  end

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    source
    write_revision('SYNTHETIC current', 1, { 'schema_version' => 1, 'start' => 'terminal',
                                             'nodes' => [{ 'id' => 'terminal', 'type' => 'end' }] }, id: draft.id)
  end

  def write_revision(name, revision, graph, id: nil, request_id: SecureRandom.uuid)
    input = JrcContactCenter::IvrDraftInput.new(
      name: name, status: 'draft', definition: graph, expected_revision: revision, request_id: request_id
    )
    JrcContactCenter::IvrDraftWrite.new(context: context).call(input: input, id: id, unit_id: unit.id)
  end

  def restore(values = body)
    post url, headers: headers, params: { local_restoration: values }, as: :json
  end

  def counts
    [draft.versions.count, Audited.audit_class.where(associated: account).count,
     JrcContactCenter::Command.where(account: account).count, JrcApprovals::Request.where(account: account).count]
  end

  def restoration_worker(ids, values, state)
    Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        state[:ready] << connection.raw_connection.backend_pid
        owner = Account.find(ids[0])
        operator = owner.account_users.find(ids[1])
        result = JrcContactCenter::IvrLocalRestoration.new(
          context: { account: owner, account_user: operator, user: operator.user }
        ).call(id: ids[2], input: values)
        state[:results] << result
      end
    rescue StandardError => e
      state[:results] << e
    end
  end

  def wait_for_restoration(state)
    pid = Timeout.timeout(8) { state[:ready].pop }
    blockers = [ApplicationRecord.connection.raw_connection.backend_pid, *state[:pids]].map { |value| Integer(value) }.join(',')
    sql = "SELECT pg_blocking_pids(#{Integer(pid)}) && ARRAY[#{blockers}]::integer[]"
    Timeout.timeout(8) do
      ApplicationRecord.connection.uncached { sleep 0.02 until ApplicationRecord.connection.select_value(sql) }
    end
    state[:pids] << pid
  end

  def race_restorations(values)
    ids = [account.id, member.id, draft.id]
    state = { ready: Queue.new, results: Queue.new, pids: [] }
    workers = []
    account.with_lock do
      values.each do |value|
        workers << restoration_worker(ids, value.deep_stringify_keys, state)
        wait_for_restoration(state)
      end
      yield if block_given?
    end
    finish_restoration_workers!(workers)
    [Array.new(workers.length) { Timeout.timeout(8) { state[:results].pop } }, state[:pids]]
  ensure
    finish_restoration_workers!(workers || [])
  end

  def finish_restoration_workers!(workers)
    workers.each { |worker| worker.join(20) }
    raise 'Native restoration worker did not finish safely' if workers.any?(&:alive?)
  end

  it 'creates a new native version and a redacted restoration audit without rewriting history or applying PBX state' do
    historical = draft.versions.order(:revision).map(&:attributes)
    restore
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.fetch('item')).to include('revision' => 3, 'local_only' => true, 'provider_applied' => false)
    expect(draft.versions.where(revision: [1, 2]).order(:revision).map(&:attributes)).to eq(historical)
    expect(draft.latest_version.definition).to eq(source.definition)
    audit = Audited.audit_class.find_by!(auditable: draft.latest_version, action: 'copy')
    expect(audit.audited_changes.fetch('ivr_local_restoration')).to include(
      'source_revision' => 1, 'source_sha256' => source.integrity_sha256,
      'justification' => body.fetch(:justification), 'local_only' => true, 'provider_applied' => false
    )
    expect(audit.audited_changes.to_json).not_to include('SYNTHETIC source', '"nodes"', '"start"')
    expect([JrcContactCenter::Command.where(account: account).count, JrcApprovals::Request.where(account: account).count]).to eq([0, 0])
  end

  it 'replays the same actor receipt without another revision or audit' do
    restore
    id = response.parsed_body.fetch('item').fetch('revision')
    before = counts
    restore
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('replayed' => true, 'latest_revision' => 3)
    expect(response.parsed_body.fetch('item').fetch('revision')).to eq(id)
    expect(counts).to eq(before)
  end

  it 'rejects a changed reason for the same nonce and preserves the accepted version and provenance' do
    restore
    before = counts
    restore(body.merge(justification: 'SYNTHETIC changed purpose'))
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body).to include('error' => 'stale_ivr_local_restoration')
    expect(counts).to eq(before)
  end

  it 'never converts an ordinary native write receipt into a forged restoration receipt' do
    write_revision(source.name, 2, source.definition, id: draft.id, request_id: body.fetch(:request_id))
    before = counts
    restore
    expect(response).to have_http_status(:conflict)
    expect(counts).to eq(before)
    expect(Audited.audit_class.where(associated: account, action: 'copy')).to be_empty
  end

  it 'rejects a source digest mismatch before creating any new version' do
    before = counts
    restore(body.merge(source_sha256: '0' * 64))
    expect(response).to have_http_status(:conflict)
    expect(counts).to eq(before)
    expect(draft.latest_version.revision).to eq(2)
  end

  it 'requires the submitted current revision and preserves a concurrent accepted update' do
    write_revision('SYNTHETIC concurrent', 2, definition, id: draft.id)
    before = counts
    restore
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body).to include('error' => 'stale_ivr_revision')
    expect(counts).to eq(before)
    expect(draft.latest_version.name).to eq('SYNTHETIC concurrent')
  end

  it 'rejects overrides, missing reasons and malformed identities instead of dropping authorization fields' do
    before = counts
    [body.merge(actor_user_id: actor.id), body.merge(justification: ''),
     body.merge(justification: 'x' * 2001), body.merge(source_revision: 1.0),
     body.merge(expected_revision: nil), body.merge(request_id: false), body.merge(source_sha256: [])].each do |invalid|
      restore(invalid)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(counts).to eq(before)
    end
  end

  it 'revalidates the same authenticated actor after eligibility revocation' do
    body
    JrcContactCenter::AccessGrant.find_by!(account_user: member).update!(eligible: false)
    before = counts
    restore
    expect(response).to have_http_status(:unauthorized)
    expect(counts).to eq(before)
  end

  it 'revalidates a restricted profile without an administrator fallback' do
    body
    member.update!(custom_role: create(:custom_role, account: account, permissions: ['jrc_contact_center_view']))
    before = counts
    restore
    expect(response).to have_http_status(:unauthorized)
    expect(counts).to eq(before)
  end

  it 'rolls back the native version and both audits if the mandatory restoration evidence cannot be persisted' do
    before = counts
    allow(Audited.audit_class).to receive(:create!).and_wrap_original do |original, *args, **kwargs|
      fields = kwargs.presence || args.first
      raise ActiveRecord::StatementInvalid, 'SYNTHETIC mandatory restoration audit unavailable' if
        fields.fetch(:audited_changes).key?('ivr_local_restoration')

      original.call(*args, **kwargs)
    end
    restore
    expect(response).to have_http_status(:internal_server_error)
    expect(counts).to eq(before)
    expect(draft.latest_version.revision).to eq(2)
  end

  it 'does not read or restore another account draft by a known ID' do
    other = create(:account)
    other.enable_features!('jrc_contact_center')
    other_actor = create(:user, :contact_center_eligible, account: other, role: :administrator)
    post url, headers: other_actor.create_new_auth_token, params: { local_restoration: body }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include('SYNTHETIC source', 'SYNTHETIC current')
    expect(draft.versions.count).to eq(2)
  end

  it 'serializes duplicate restoration nonces across distinct real PostgreSQL backends into one version and audit' do
    results, pids = race_restorations([body, body])
    expect(results).to all(be_a(Hash))
    expect(results.map { |value| value.fetch(:version).id }.uniq.length).to eq(1)
    expect(results.map { |value| value.fetch(:replayed) }.sort_by(&:to_s)).to eq([false, true])
    expect(pids.uniq.length).to eq(2)
    expect(pids).not_to include(ApplicationRecord.connection.raw_connection.backend_pid)
    expect([draft.versions.count, Audited.audit_class.where(associated: account, action: 'copy').count]).to eq([3, 1])
  end

  it 'revalidates eligibility after an actual blocked PostgreSQL worker resumes without creating a version' do
    before = counts
    after_revocation = nil
    results, = race_restorations([body]) do
      JrcContactCenter::AccessGrant.find_by!(account_user: member).update!(eligible: false)
      after_revocation = counts
    end
    expect(results.sole.class.name).to eq('Pundit::NotAuthorizedError')
    expect(after_revocation).to eq([before[0], before[1] + 1, before[2], before[3]])
    expect(counts).to eq(after_revocation)
    expect(draft.latest_version.revision).to eq(2)
  end

  it 'rejects a concurrently conflicting justification for the same nonce without a partial second receipt' do
    results, = race_restorations([body, body.merge(justification: 'SYNTHETIC conflicting concurrent purpose')])
    accepted = results.grep(Hash)
    rejected = results.grep(JrcContactCenter::OperationError)
    expect(accepted.length).to eq(1)
    expect(rejected.map(&:message)).to eq(['stale_ivr_local_restoration'])
    expect([draft.versions.count, Audited.audit_class.where(associated: account, action: 'copy').count]).to eq([3, 1])
    audit = Audited.audit_class.find_by!(associated: account, action: 'copy')
    expect(audit.audited_changes.fetch('ivr_local_restoration')).to eq(accepted.sole.fetch(:local_restoration))
  end

  it 'does not acknowledge another eligible actor receipt through a guessed restoration UUID' do
    restore
    other = create(:user, :contact_center_eligible, account: account, role: :administrator)
    before = counts
    post url, headers: other.create_new_auth_token, params: { local_restoration: body }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(counts).to eq(before)
    expect(draft.latest_version.revision).to eq(3)
  end
end
