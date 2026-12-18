require 'rails_helper'
require 'timeout'

# Real PostgreSQL sessions in the already owned disposable runner database.
# This proves coordination; no PABX, OpenAI or Supabase request is executed.
RSpec.describe JrcVoiceQuality::CallProcessingLock do
  self.use_transactional_tests = false

  let(:call_id) { "SYNTHETIC-call-analysis-lock-#{SecureRandom.hex(12)}" }
  let(:lock) { described_class.new(account_id: 42, call_id: call_id) }
  let(:observations) { [] }

  around do |example|
    config = ApplicationRecord.connection_db_config.configuration_hash
    database = ApplicationRecord.connection.current_database
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            %w[jrc_sd_bc_portal_concurrency_20261025_test corporate_gratuity_disposable].include?(database)
    raise 'Owned PostgreSQL analysis lock probe required' unless owned && !ApplicationRecord.connection.transaction_open?

    observations.clear
    example.run
    next if example.exception || observations.empty?

    proof = { synthetic: true, source_sha: ENV.fetch('GITHUB_SHA'), database: database,
              observed_native_sessions: observations, external_provider_execution: false }
    File.write("/tmp/call-center-nico-processing-lock-#{SecureRandom.hex(12)}.json", JSON.pretty_generate(proof))
  end

  it 'yields exactly once and returns the result while releasing the native session lock' do
    yields = 0
    result = lock.call do
      yields += 1
      :actual_result
    end
    expect(result).to eq(:actual_result)
    expect(yields).to eq(1)
    expect(described_class.new(account_id: 42, call_id: call_id).call { :reacquired }).to eq(:reacquired)
  end

  it 'preserves a work exception and releases the lock for a subsequent request' do
    expect { lock.call { raise ArgumentError, 'SYNTHETIC work failure' } }.to raise_error(ArgumentError, 'SYNTHETIC work failure')
    expect(described_class.new(account_id: 42, call_id: call_id).call { :reacquired }).to eq(:reacquired)
  end

  it 'rejects a concurrent same-account same-call attempt on a different actual PostgreSQL session without releasing its owner' do
    entered = Queue.new
    release = Queue.new
    main_pid = ApplicationRecord.connection.raw_connection.backend_pid
    owner = Thread.new do
      lock.call do
        entered << ApplicationRecord.connection.raw_connection.backend_pid
        release.pop
      end
    end
    begin
      owner_pid = Timeout.timeout(10) { entered.pop }
      expect(owner_pid).not_to eq(main_pid)
      2.times do
        expect { described_class.new(account_id: 42, call_id: call_id).call { raise 'Duplicate work executed' } }.to raise_error do |error|
          expect(error.class.name).to eq('JrcVoiceQuality::RecordingError')
          expect(error.code).to eq(:analysis_in_progress)
        end
      end
      observations << { owner_backend_pid: owner_pid, contender_backend_pid: main_pid, rejected_duplicates: 2 }
    ensure
      release << true
      owner.join(10)
    end
    expect(owner).not_to be_alive
    expect(owner.value).to be(true)
    expect(described_class.new(account_id: 42, call_id: call_id).call { :reacquired }).to eq(:reacquired)
  end

  %w[account call].each do |scope|
    it "does not serialize an independent #{scope} while another native session owns a different scope" do
      entered = Queue.new
      release = Queue.new
      main_pid = ApplicationRecord.connection.raw_connection.backend_pid
      owner = Thread.new do
        lock.call do
          entered << ApplicationRecord.connection.raw_connection.backend_pid
          release.pop
        end
      end
      begin
        owner_pid = Timeout.timeout(10) { entered.pop }
        expect(owner_pid).not_to eq(main_pid)
        other_account = scope == 'account' ? 43 : 42
        other_call = scope == 'call' ? "#{call_id}-other" : call_id
        expect(described_class.new(account_id: other_account, call_id: other_call).call { :independent }).to eq(:independent)
        observations << { owner_backend_pid: owner_pid, contender_backend_pid: main_pid, independent_scope: scope, completed: true }
      ensure
        release << true
        owner.join(10)
      end
      expect(owner).not_to be_alive
      expect(owner.value).to be(true)
    end
  end

  it 'rejects malformed coordination identities rather than assigning a shared default identity' do
    [[0, call_id], [nil, call_id], ['42', call_id], [42, nil], [42, '']].each do |account, identifier|
      expect { described_class.new(account_id: account, call_id: identifier) }.to raise_error do |error|
        expect(error.class.name).to eq('JrcVoiceQuality::ConfigurationError')
        expect(error.code).to eq(:configuration_missing)
      end
    end
  end
end
