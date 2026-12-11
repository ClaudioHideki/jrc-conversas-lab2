# frozen_string_literal: true

require 'rails_helper'
require 'timeout'

RSpec.describe 'Institutional synthesis commits one independent native effect' do
  self.use_transactional_tests = false
  include_context 'with an institutional synthesis request'

  let(:race) { { workers: [], arrived: Queue.new, release: Queue.new, results: Queue.new, stages: Queue.new, saved: Queue.new } }

  after do
    6.times { race[:release] << true }
    race[:workers].each { |worker| worker.join(20) }
    raise 'Owned synthesis worker still active' if race[:workers].any?(&:alive?)
  end

  def worker(label, identifiers, &operation)
    race[:workers] << Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        pid = connection.raw_connection.backend_pid
        race[:arrived] << { label: label, pid: pid }
        current = { account: Account.find(identifiers[:account]), user: User.find(identifiers[:user]),
                    account_user: AccountUser.find(identifiers[:account_user]) }
        race[:results] << { label: label, pid: pid, value: operation.call(current) }
      rescue StandardError => error
        race[:results] << { label: label, pid: pid, value: error }
      end
    end
  end

  def next_event(queue)
    Timeout.timeout(20) { queue.pop }
  end

  def wait_for_account_mutex(owner, contender)
    Timeout.timeout(10) do
      loop do
        connection = ApplicationRecord.connection
        connection.execute('SELECT pg_stat_clear_snapshot()')
        value = connection.select_value(<<~SQL.squish)
          SELECT #{Integer(owner)} = ANY(pg_blocking_pids(#{Integer(contender)}))
            AND EXISTS (SELECT 1 FROM pg_stat_activity WHERE pid = #{Integer(contender)}
              AND wait_event_type = 'Lock' AND query LIKE '%accounts%' AND query LIKE '%FOR UPDATE%')
        SQL
        return true if value

        sleep 0.02
      end
    end
  end

  def receipt(action, evidence)
    value = { action: action, source_sha: ENV.fetch('GITHUB_SHA'), synthetic: true, external_provider_execution: false,
              database: ApplicationRecord.connection_db_config.database, observed_native_sessions: [evidence] }
    File.write("/tmp/call-center-synthesis-race-#{action}.json", JSON.pretty_generate(value))
  end

  it 'replays a concurrent in-flight key without a second provider request or a hidden transaction' do
    ids = context.transform_values(&:id)
    target = unit.id
    request_key = key
    input = parameters
    stub_request(:post, speech_endpoint).to_return do
      race[:stages] << { owner_backend_pid: ApplicationRecord.connection.raw_connection.backend_pid,
                        transactions_during_HTTP: ApplicationRecord.connection.open_transactions }
      Timeout.timeout(15) { race[:release].pop }
      { status: 200, body: bytes, headers: { 'Content-Type' => 'audio/wav' } }
    end
    worker('first', ids) do |scope|
      JrcContactCenter::AudioSynthesisGeneration.new(context: scope).call(unit_id: target, key: request_key, parameters: input)
    end
    first = next_event(race[:arrived])
    observed = next_event(race[:stages])
    worker('replay', ids) do |scope|
      JrcContactCenter::AudioSynthesisGeneration.new(context: scope).call(unit_id: target, key: request_key, parameters: input)
    end
    second = next_event(race[:arrived])
    replay = next_event(race[:results])
    expect(replay[:label]).to eq('replay')
    expect(replay[:value].state).to eq('processing')
    race[:release] << true
    completed = next_event(race[:results])
    expect(completed[:value].id).to eq(replay[:value].id)
    expect(completed[:value].state).to eq('ready')
    expect(observed[:transactions_during_HTTP]).to eq(0)
    expect(first[:pid]).not_to eq(second[:pid])
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
    receipt('duplicate', observed.merge(contender_backend_pid: second[:pid], request_id: completed[:value].id, provider_requests: 1))
  end

  it 'refuses committed permission withdrawal after a real Account mutex wait without calling the provider' do
    ids = context.transform_values(&:id)
    target = unit.id
    request_key = key
    input = parameters
    role_id = member.custom_role_id
    race[:workers] << Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        Account.find(ids[:account]).with_lock do
          race[:stages] << connection.raw_connection.backend_pid
          Timeout.timeout(15) { race[:release].pop }
          CustomRole.find(role_id).update!(permissions: ['jrc_contact_center_view'])
        end
      end
    end
    owner = next_event(race[:stages])
    worker('denied', ids) do |scope|
      JrcContactCenter::AudioSynthesisGeneration.new(context: scope).call(unit_id: target, key: request_key, parameters: input)
    end
    contender = next_event(race[:arrived])[:pid]
    expect(wait_for_account_mutex(owner, contender)).to be(true)
    race[:release] << true
    result = next_event(race[:results])
    expect(result[:value].class.name).to eq('Pundit::NotAuthorizedError')
    expect(JrcContactCenter::AudioSynthesisRequest.where(account: account)).to be_empty
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
    receipt('revocation', owner_backend_pid: owner, contender_backend_pid: contender, actual_account_mutex_wait: true, provider_requests: 0)
  end

  it 'serializes two actual native saves into one version and one immutable source link' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    ids = context.transform_values(&:id)
    target = unit.id
    request_key = key
    allow(JrcContactCenter::PrivateAudioBlob).to receive(:upload).and_wrap_original do |original, **arguments|
      blob = original.call(**arguments)
      race[:stages] << true
      Timeout.timeout(15) { race[:release].pop }
      blob
    end
    allow(JrcContactCenter::AudioSynthesisVersion).to receive(:create!).and_wrap_original do |original, **arguments|
      value = original.call(**arguments)
      race[:saved] << ApplicationRecord.connection.raw_connection.backend_pid
      Timeout.timeout(15) { race[:release].pop }
      value
    end
    2.times do |index|
      worker("save#{index}", ids) do |scope|
        JrcContactCenter::AudioSynthesisSave.new(context: scope).call(
          unit_id: target, key: request_key, attributes: { name: 'SYNTHETIC concurrent save' }
        )
      end
    end
    pids = [next_event(race[:arrived])[:pid], next_event(race[:arrived])[:pid]]
    2.times { next_event(race[:stages]) }
    2.times { race[:release] << true }
    owner = next_event(race[:saved])
    contender = (pids - [owner]).sole
    expect(wait_for_account_mutex(owner, contender)).to be(true)
    race[:release] << true
    results = [next_event(race[:results]), next_event(race[:results])]
    expect(results.map { |value| value[:value].class.name }).to eq(['JrcContactCenter::AudioVersion'] * 2)
    expect(results.map { |value| value[:value].id }.uniq.length).to eq(1)
    expect(JrcContactCenter::AudioSynthesisVersion.where(audio_synthesis_request: record).count).to eq(1)
    expect(JrcContactCenter::AudioVersion.where(account: account).count).to eq(1)
    expect(record.reload.state).to eq('saved')
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
    receipt('save', owner_backend_pid: owner, contender_backend_pid: contender, actual_account_mutex_wait: true, versions: 1, origins: 1)
  end
end
