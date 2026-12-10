# frozen_string_literal: true

require 'rails_helper'
require 'timeout'
require Rails.root.join('spec/support/contact_center_native_voice_analysis')

RSpec.describe 'Native provider speech review serialization', type: :request do
  self.use_transactional_tests = false
  include_context 'with owned native voice analysis IO'

  let(:account) { create(:account, name: 'SYNTHETIC provider speech serialization') }
  let(:actor) { create(:user, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:provider) do
    account.jrc_ai_providers.create!(
      name: 'SYNTHETIC provider race', provider_type: 'openai',
      default_model: 'SYNTHETIC original chat', api_key: 'synthetic-not-an-external-key'
    )
  end

  before do
    travel_to(Time.zone.local(2026, 12, 10, 12))
    account.enable_features!('custom_roles')
  end

  it 'preserves a concurrent reviewed voice change when an older generic request omits its namespace' do
    configure_voice('tts-1')
    token = headers
    result, observed = race_generic_update(token, { settings: { usage_policy: 'provider' } }) do
      configure_voice('gpt-4o-mini-tts')
    end
    expect(result.fetch(:status)).to eq(200)
    expect(provider.reload.settings).to include(
      'usage_policy' => 'provider',
      'institutional_speech' => { 'enabled' => true, 'adapter' => 'openai_speech_v1', 'model' => 'gpt-4o-mini-tts' }
    )
    expect(result.fetch(:body).fetch('settings')).to eq(provider.settings)
    expect(Audited.audit_class.where(auditable: provider, comment: JrcAi::SpeechSynthesis::ProviderSettings::COMMENT).count).to eq(2)
    record_race('generic', observed, result.fetch(:status))
  end

  it 'rejects a request whose native administrator permission is revoked while it waits for the account mutex' do
    provider
    token = headers
    original = provider.attributes.slice('active', 'default_model', 'settings')
    role = CustomRole.create!(account: account, name: 'SYNTHETIC provider race restriction', permissions: ['jrc_contact_center_view'])
    result, observed = race_generic_update(token, { default_model: 'SYNTHETIC forbidden update', active: false }) do
      member.update!(custom_role: role)
    end
    expect(result.fetch(:status)).to eq(401)
    expect(provider.reload.attributes.slice(*original.keys)).to eq(original)
    expect(member.reload.permissions).not_to include('administrator')
    record_race('revocation', observed, result.fetch(:status))
  end

  def configure_voice(model)
    command = JrcAi::SpeechSynthesis::ProviderSettings.new(account: account, member: member, provider_id: provider.id)
    command.call(input: { 'enabled' => true, 'model' => model },
                 expected_revision: JrcAi::SpeechSynthesis::ProviderSettings.revision(provider.reload))
  end

  def race_generic_update(token, attributes)
    incoming = Queue.new
    results = Queue.new
    worker = nil
    observed = nil
    account.with_lock do
      owner = ApplicationRecord.connection.select_value('SELECT pg_backend_pid()').to_i
      path = "/api/v1/accounts/#{account.id}/jrc_ai/providers/#{provider.id}"
      worker = request_worker(path, token, attributes, incoming, results)
      contender = Timeout.timeout(10) { incoming.pop }
      observed = wait_for_account_mutex(owner, contender, results)
      yield
    end
    [request_result(results), observed]
  ensure
    raise 'Owned provider request did not terminate after its mutex was released' if worker && !worker.join(15)
  end

  def request_result(results)
    result = Timeout.timeout(15) { results.pop }
    raise result if result.is_a?(Exception)

    result
  end

  def request_worker(path, token, attributes, incoming, results)
    Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        incoming << connection.select_value('SELECT pg_backend_pid()').to_i
        session = ActionDispatch::Integration::Session.new(Rails.application)
        session.patch(path, headers: token, params: { provider: attributes }, as: :json)
        response = session.response
        body = response.media_type == 'application/json' && response.body.present? ? JSON.parse(response.body) : {}
        results << { status: response.status, body: body }
      end
    rescue StandardError => e
      results << e
    end
  end

  def wait_for_account_mutex(owner, contender, results)
    raise 'Distinct native PostgreSQL sessions required' unless owner.positive? && contender.positive? && owner != contender

    connection = ApplicationRecord.connection
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 8
    loop do
      if account_mutex_waiting?(connection, owner, contender)
        return { owner_backend_pid: owner, contender_backend_pid: contender, actual_account_mutex_wait: true }
      end
      raise 'Provider request completed without its required native account mutex' unless results.empty?
      raise 'Native provider account mutex wait was not observed' if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline

      sleep 0.02
    end
  end

  def account_mutex_waiting?(connection, owner, contender)
    connection.execute('SELECT pg_stat_clear_snapshot()')
    blockers = connection.select_values("SELECT unnest(pg_blocking_pids(#{Integer(contender)}))").map(&:to_i)
    activity = connection.select_one("SELECT wait_event_type, query FROM pg_stat_activity WHERE pid = #{Integer(contender)}")
    query = activity&.fetch('query', '').to_s
    blockers.include?(owner) && activity&.fetch('wait_event_type') == 'Lock' &&
      query.include?('"accounts"') && query.include?('FOR UPDATE')
  end

  def record_race(kind, observation, status)
    source = ENV.fetch('GITHUB_SHA')
    raise 'Exact product SHA required for native evidence' unless source.match?(/\A[0-9a-f]{40}\z/)

    receipt = { source_sha: source, synthetic: true, external_provider_execution: false,
                database: ApplicationRecord.connection.current_database, action: kind, http_status: status,
                observed_native_sessions: [observation] }
    File.write("/tmp/call-center-speech-provider-race-#{kind}.json", JSON.generate(receipt))
  end
end
