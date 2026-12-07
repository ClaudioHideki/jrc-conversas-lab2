# frozen_string_literal: true

require 'rails_helper'
require 'timeout'

# PostgreSQL contenders are real. Only the external media boundary is held at a
# deterministic seam; permission persistence and final authorization are native.
RSpec.describe 'Selected recording ZIP current authority under PostgreSQL contention', :pabx do
  self.use_transactional_tests = false

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = [Rails.env.test?, ENV['GITHUB_ACTIONS'] == 'true', ENV['RUNNER_ENVIRONMENT'] == 'github-hosted',
             config.configuration_hash[:host] == '127.0.0.1', ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15',
             ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'].all?
    raise 'Owned disposable recording archive database required' unless owned
    raise 'Committed recording archive fixtures required' if ApplicationRecord.connection.transaction_open?

    example.run
  end

  include_context 'with native authorized recording archive source'

  let(:state) { { ready: Queue.new, results: Queue.new, fetching: Queue.new, release: Queue.new } }
  let(:media_provider) { instance_double(Pabx::Provider) }

  before do
    account.enable_features!('audit_logs')
    allow(Pabx::Provider).to receive(:new).and_return(media_provider)
  end

  def archive_worker
    ids = [account.id, member.id, actor.id, record.id, source_call.id]
    shared = state
    Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        shared[:ready] << connection.raw_connection.backend_pid
        shared[:results] << execute_archive(ids)
      end
    rescue StandardError => e
      shared[:results] << e
    end
  end

  def execute_archive(ids)
    context = { account: Account.find(ids[0]), account_user: AccountUser.find(ids[1]), user: User.find(ids[2]) }
    selection = [{ 'recording_id' => ids[3].to_s, 'call_session_id' => ids[4].to_s }]
    JrcContactCenter::RecordingArchives.new(context: context).call(items: selection)
  end

  def join_archive_worker(worker)
    worker.join(20)
    raise 'Owned recording archive contender remained active' if worker.alive?
  end

  it 'proves a waiting native backend and rejects a download right withdrawn before authorization acquires the account lock' do
    worker = nil
    expect(media_provider).not_to receive(:recording)
    begin
      account.with_lock do
        worker = archive_worker
        pid = Timeout.timeout(8) { state[:ready].pop }
        query = "SELECT pg_backend_pid() = ANY(pg_blocking_pids(#{Integer(pid)}))"
        Timeout.timeout(8) { sleep 0.02 until ApplicationRecord.connection.select_value(query) == true }
        role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
      end
    ensure
      join_archive_worker(worker) if worker
    end
    result = Timeout.timeout(8) { state[:results].pop }
    expect(result.class.name).to eq('Pundit::NotAuthorizedError')
    expect(Audited.audit_class.where(associated: account, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
  end

  it 'allows native permission withdrawal during external I/O and withholds already fetched bytes after final reauthorization' do
    shared = state
    bytes = audio
    allow(media_provider).to receive(:recording) do
      shared[:fetching] << true
      Timeout.timeout(12) { shared[:release].pop }
      { body: bytes, content_type: 'audio/wav' }
    end
    worker = archive_worker
    begin
      pid = Timeout.timeout(8) { state[:ready].pop }
      Timeout.timeout(8) { state[:fetching].pop }
      expect(pid).not_to eq(ApplicationRecord.connection.raw_connection.backend_pid)
      Timeout.timeout(8) do
        account.with_lock do
          role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
        end
      end
    ensure
      state[:release] << true
      join_archive_worker(worker)
    end
    result = Timeout.timeout(8) { state[:results].pop }
    expect(result.class.name).to eq('Pundit::NotAuthorizedError')
    expect(Audited.audit_class.where(associated: account, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
    expect(record.reload.has_recording).to be(true)
  end

  it 'rolls back every native receipt after an actual PostgreSQL CHECK rejects the second selected download audit' do
    first, call = second_source
    items = [{ 'recording_id' => record.id.to_s, 'call_session_id' => source_call.id.to_s },
             { 'recording_id' => first.id.to_s, 'call_session_id' => call.id.to_s }]
    originals = [record, first].map(&:attributes)
    allow(media_provider).to receive(:recording).and_return(body: audio, content_type: 'audio/wav')
    connection = ApplicationRecord.connection
    table = Audited.audit_class.quoted_table_name
    name = connection.quote_column_name("jrc_cc_recording_archive_fault_#{account.id}")
    condition = "associated_type = 'Account' AND associated_id = #{Integer(account.id)} AND " \
                "auditable_type = 'TelephonyCallRecord' AND auditable_id = #{Integer(first.id)} AND " \
                "comment = 'jrc_contact_center_recording_access_v1'"
    installed = false
    begin
      connection.execute("ALTER TABLE #{table} ADD CONSTRAINT #{name} CHECK (NOT (#{condition}))")
      installed = true
      context = { account: account, account_user: member, user: actor }
      expect { JrcContactCenter::RecordingArchives.new(context: context).call(items: items) }
        .to raise_error(ActiveRecord::StatementInvalid) { |failure| expect(failure.cause.class.name).to eq('PG::CheckViolation') }
      expect(Audited.audit_class.where(associated: account, comment: 'jrc_contact_center_recording_access_v1')).to be_empty
      expect([record, first].map { |row| row.reload.attributes }).to eq(originals)
    ensure
      connection.execute("ALTER TABLE #{table} DROP CONSTRAINT #{name}") if installed
    end
  end
end
