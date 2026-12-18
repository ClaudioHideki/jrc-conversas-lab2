# frozen_string_literal: true

# Independent public service checks. Original restricted examples run separately, untouched.
require 'rails_helper'
require 'timeout'
require Rails.root.join('script/jrc_call_center_recordings_seed')
raise 'Wrong Lab runner' unless Rails.env.test? && ENV['GITHUB_REPOSITORY'] == 'ClaudioHideki/jrc-conversas-lab2' &&
  ENV['GITHUB_REPOSITORY_ID'] == '1402004925' && ENV['GITHUB_REF_NAME'] == 'codex/control-desk-visual-five-ci-20261218' &&
  ENV['GITHUB_RUN_ATTEMPT'] == '1' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
  ENV['GITHUB_ACTIONS'] == 'true' && ENV['GITHUB_EVENT_NAME'] == 'workflow_dispatch' &&
  ENV.fetch('EXPECTED_INFRA_SHA') == ENV.fetch('GITHUB_SHA') && ENV.fetch('SOURCE_SHA') == 'b433ac32f145f56575abd5f232d0f0c53bfcbff8' &&
  IO.popen(%w[git rev-parse HEAD], &:read).strip == ENV.fetch('SOURCE_SHA')
raise 'Unexpected services' unless ApplicationRecord.connection.current_database == 'jrc_sd_bc_portal_concurrency_20261025_test' &&
  ApplicationRecord.connection_db_config.configuration_hash[:host] == '127.0.0.1' &&
  ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' && !ENV['DATABASE_URL'] && !ENV['GH_TOKEN']
WebMock.disable_net_connect!(allow_localhost: true)

RSpec.describe 'LAB2 native local queue writes', type: :request do
  include_context 'with a local IVR audio reference'
  self.use_transactional_tests = false

  def under_lock(count)
    raise 'Open fixture transaction' if ApplicationRecord.connection.transaction_open?
    audio_proof
    target = voice_queue
    request = { 'unit_id' => unit.id.to_s, 'queue_id' => target.id.to_s, 'status' => 'linked',
                'queue_revision' => JrcContactCenter::ConfigurationRevision.token(target.reload),
                'idempotency_key' => SecureRandom.uuid, 'reviewed' => true, 'audio_reference' => audio_reference_for(audio_version) }
    ids = [account.id, member.id, actor.id]
    pool = ApplicationRecord.connection_pool
    channel = Queue.new
    tasks = []
    connection = ApplicationRecord.connection
    Account.find(ids[0]).with_lock do
      count.times do
        tasks << Thread.new do
          pool.with_connection do |db|
            ctx = { account: Account.find(ids[0]), account_user: AccountUser.find(ids[1]), user: User.find(ids[2]) }
            writer = JrcContactCenter::QueueAudioBindings.new(context: ctx, unit_id: request.fetch('unit_id'))
            channel << db.raw_connection.backend_pid
            writer.save!(request.deep_dup)
          end
        rescue Pundit::NotAuthorizedError => error
          error
        end
      end
      pids = Timeout.timeout(15) { Array.new(count) { Integer(channel.pop) } }
      expect(pids.uniq.size).to eq(count)
      expect(pids).not_to include(connection.raw_connection.backend_pid)
      Timeout.timeout(12) do
        loop do
          connection.execute('SELECT pg_stat_clear_snapshot()')
          waiting = connection.select_values("SELECT pid FROM pg_stat_activity WHERE pid IN (#{pids.join(',')}) AND wait_event_type='Lock' AND cardinality(pg_blocking_pids(pid))>0 AND query ILIKE '%accounts%'")
          break if waiting.map(&:to_i).sort == pids.sort
          sleep 0.025
        end
      end
      yield if block_given?
    end
    [request, Timeout.timeout(25) { tasks.map(&:value) }]
  ensure
    tasks&.each { |job| job.join(15) }
    raise 'Worker leak' if tasks&.any?(&:alive?)
  end

  it 'serializes two real writes with one durable receipt and one audit' do
    input, outcomes = under_lock(2)
    expect(outcomes.map { |row| row.fetch('binding').fetch('id') }).to eq([input.fetch('idempotency_key')] * 2)
    expect(Audited.audit_class.where(auditable: voice_queue, action: 'update').count).to eq(1)
    expect(voice_queue.reload.settings).to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'denies a waiting writer after authorization is withdrawn and leaves the blob intact' do
    _, outcomes = under_lock(1) { member.custom_role.update!(permissions: ['jrc_contact_center_view']) }
    expect(outcomes.sole).to be_a(Pundit::NotAuthorizedError)
    expect(voice_queue.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
    expect(Audited.audit_class.where(auditable: voice_queue, action: 'update')).to be_empty
    expect(audio_version.reload.blob.download).to eq(bytes)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end
end

RSpec.describe 'LAB2 native recording-linked CRM isolation', :pabx do
  include_context 'with native manual recording ticket intake'

  def assert_refusal(recipient)
    flags = account.reload.feature_flags
    permissions = role.reload.permissions
    expect do
      JrcContactCenter::SyntheticRecordingCustomerRecordsSeed.call(account: account, operator: member, viewer: recipient, record: record)
    end.to raise_error(RuntimeError, 'Owned recording customer context runner required')
    expect(account.reload.feature_flags).to eq(flags)
    expect(role.reload.permissions).to eq(permissions)
    expect(JrcCrm::Deal.where(account: account)).to be_empty
  end

  it 'keeps the legacy data loader closed on an ordinary LAB2 account' do
    assert_refusal(member)
  end

  it 'does not change either account when a foreign recipient is supplied' do
    foreign = create(:user, account: create(:account)).account_users.sole
    other = foreign.reload.attributes
    assert_refusal(foreign)
    expect(foreign.reload.attributes).to eq(other)
    expect(JrcCrm::Deal.where(account_id: foreign.account_id)).to be_empty
  end

  it 'filters independently created CRM rows by real contact, unit and owner' do
    expect(source_call.reload.contact_id).to eq(sd_contact.id)
    account.enable_features!('jrc_crm')
    role.update!(permissions: (role.permissions + %w[jrc_crm jrc_service_desk_history_view]).uniq)
    member.update!(crm_enabled: true)
    account.jrc_crm_user_business_units.where(user: actor).sole.update!(scope: 'BUSINESS_UNIT', company: company, business_unit: business)
    colleague = create(:user, account: account)
    other = account.jrc_crm_business_units.create!(operating_company: company, code: 'LAB2B', name: 'SYNTHETIC separate unit')
    pipeline = JrcCrm::Pipeline.create!(account: account, name: 'SYNTHETIC LAB2', key: 'synthetic-lab2', position: 1, active: true)
    stage = JrcCrm::Stage.create!(account: account, pipeline: pipeline, name: 'SYNTHETIC LAB2', key: 'synthetic-lab2', position: 1,
                                  active: true, probability: 0, is_terminal: false, is_won: false, is_lost: false)
    insert = lambda do |owner, unit_id|
      JrcCrm::Deal.create!(account: account, owner: owner, pipeline: pipeline, stage: stage, business_unit_id: unit_id,
                           contact: sd_contact, company_id: sd_contact.company_id, status: 'open', currency: 'BRL', value_cents: 0,
                           title: "SYNTHETIC LAB2 #{SecureRandom.uuid}")
    end
    own = Array.new(26) { insert.call(actor, business.id).id }
    hidden = [insert.call(colleague, business.id), insert.call(actor, nil), insert.call(actor, other.id)]
    expect(account.jrc_crm_deals.where(id: own + hidden.map(&:id)).count).to eq(29)
    view = JrcCustomers::SubjectSources.new(account: account, user: actor, account_user: member, contact: sd_contact)
    expect(view.deals.pluck(:id)).to match_array(own)
    expect(view.deals.where(id: hidden.map(&:id))).to be_empty
  end
end
