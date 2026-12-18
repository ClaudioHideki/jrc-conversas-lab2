# frozen_string_literal: true

require 'rails_helper'
require 'timeout'

RSpec.describe 'Native recording protocol current Service Desk contention', :pabx do
  self.use_transactional_tests = false
  include_context 'with native manual recording ticket intake'

  let(:state) { { external: Queue.new, release: Queue.new, results: Queue.new } }
  let(:metric_reader) { instance_double(JrcVoiceQuality::AnalysisMetricReader) }

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Owned committed protocol contention database required' unless owned && !ApplicationRecord.connection.transaction_open?

    example.run
  end

  def report_worker(ids, number)
    Thread.new do
      ApplicationRecord.connection_pool.with_connection do
        reader = JrcContactCenter::RecordingQualityReport.new(account: Account.find(ids[0]), member: AccountUser.find(ids[1]))
        state[:results] << reader.call(ticket_protocol: number) { |_source, _relation, metrics| metrics.summary }
      end
    rescue StandardError => e
      state[:results] << e
    end
  end

  it 'allows a real concurrent Service Desk revocation during provider I/O and refuses the former protocol cohort' do
    ticket = JrcContactCenter::RecordingTicketIntake.new(account: account, member: member).call(
      recording_id: record.id, unit_id: sd_unit.id, attributes: ticket_input.fetch('ticket'), idempotency_key: SecureRandom.uuid
    )
    expected = [account.id, [record.external_unique_id]]
    allow(JrcVoiceQuality::AnalysisMetricReader).to receive(:new).and_return(metric_reader)
    allow(metric_reader).to receive(:call) do |**parameters|
      raise 'Exact permitted protocol cohort required before provider I/O' unless parameters.values_at(:account_id, :call_ids) == expected

      state[:external] << ApplicationRecord.connection.raw_connection.backend_pid
      Timeout.timeout(8) { state[:release].pop }
      {}
    end
    thread = report_worker([account.id, member.id], ticket.id.to_s)
    begin
      provider_pid = Timeout.timeout(8) { state[:external].pop }
      account.with_lock do
        ApplicationRecord.connection.execute("SET LOCAL lock_timeout = '1500ms'")
        role.update!(permissions: role.permissions - ['jrc_service_desk_tickets_view'])
      end
    ensure
      state[:release] << true
      thread.join(20)
      raise 'Owned protocol contender remained active' if thread.alive?
    end
    expect(provider_pid).not_to eq(ApplicationRecord.connection.raw_connection.backend_pid)
    expect(Timeout.timeout(8) { state[:results].pop }).to be_a(Pundit::NotAuthorizedError)
    expect(JrcServiceDesk::Ticket.where(account: account).count).to eq(1)
  end
end
