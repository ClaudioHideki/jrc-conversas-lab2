# frozen_string_literal: true

require 'rails_helper'

# Real HTTP, PostgreSQL, personal PABX and corporate scopes. Only the remote
# metric read is substituted, never authority, native SQL or persisted audits.
RSpec.describe 'Control Desk complete scoped original quality report', :pabx, type: :request do
  include_context 'with native authorized quality review source'
  include ContactCenterQualityScaleStatistics

  around do |example|
    owned_quality_scale_database! if example.metadata[:cc_owned_quality_scale]
    example.run
  end

  let(:headers) { actor.create_new_auth_token }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/quality_report" }
  let(:metric_reader) { instance_double(JrcVoiceQuality::AnalysisMetricReader) }
  let(:metric_rows) { {} }
  let(:review_values) do
    snapshot = JrcContactCenter::QualityAnalysisSnapshot.new(analysis: analysis, authorized_call_id: record.external_unique_id)
    { 'classification' => 'negative', 'adjusted_summary' => 'SYNTHETIC private human summary', 'adjusted_themes' => [],
      'recommendation_ids' => [], 'justification' => 'SYNTHETIC private human reason', 'expected_revision' => 0,
      'expected_source_sha256' => snapshot.sha256, 'request_id' => SecureRandom.uuid }
  end

  def metric_row(call_id, sentiment: 'positivo', score: 0)
    { 'account_id' => account.id, 'call_id' => call_id, 'analise_id' => "SYNTHETIC-#{call_id}",
      'analise_criada_em' => 1.minute.ago.iso8601(6), 'sentimento_cliente' => sentiment, 'sentimento_atendente' => nil, 'nota_final' => score }
  end

  def another_record(index, target_queue = queue)
    call = source_call.dup
    call.assign_attributes(external_session_id: "SYNTHETIC-quality-#{index}", correlation_id: "SYNTHETIC-quality-origin-#{index}",
                           current_queue: target_queue)
    call.save!
    leg = source_call.legs.first.dup
    leg.call_session = call
    leg.queue = target_queue
    leg.save!
    copy = record.dup
    copy.external_unique_id = call.external_session_id
    copy.save!
    copy
  end

  # Actual model validations and native callbacks remain enabled; source I/O
  # alone is substituted. This is read-scale QA, not provider throughput proof.
  def scale_cohort(size)
    size.times { |index| another_record("scale-#{index}") }
    prepare_owned_scale_statistics
  end

  # Failure-only SQL timings and application locations; never SQL text,
  # bindings, rows, headers, credentials or exception payloads.
  def scale_query_diagnostic(payload, duration)
    app_path = Rails.root.join('app').to_s
    sites = caller_locations.select { |site| site.path.start_with?(app_path) }.first(4)
    { duration_ms: duration.round(2), sql_sha256: Digest::SHA256.hexdigest(payload.fetch(:sql)),
      bind_count: Array(payload[:binds]).length, failure_class: payload.dig(:exception, 0),
      source: sites.map { |site| { file: site.path.delete_prefix(Rails.root.to_s), line: site.lineno } } }
  end

  def scale_query_plan
    raw, query_sha256 = JrcContactCenter::AuthorityTransaction.call(account: account, member: member) do
      reader = JrcContactCenter::RecordedCalls.new(account: account, member: member)
      relation = reader.filtered({ page: 2 }).reorder(:id).limit(JrcContactCenter::RecordingQualityReport::MAX_RECORDS + 1)
      relation = relation.select(:id, :external_unique_id, :updated_at)
      sql = relation.to_sql
      plan = ApplicationRecord.connection.select_value("EXPLAIN (FORMAT JSON) #{sql}")
      [plan, Digest::SHA256.hexdigest(sql)]
    end
    parsed = raw.is_a?(String) ? JSON.parse(raw) : raw
    safe_scale_plan_node(parsed.first.fetch('Plan')).merge('sql_sha256' => query_sha256)
  rescue StandardError => e
    { diagnostic_error_class: e.class.name }
  end

  # Only source structure and estimates. Never SQL, bindings or literal values.
  def safe_scale_plan_node(node)
    visible = node.slice('Node Type', 'Parent Relationship', 'Relation Name', 'Alias', 'Join Type', 'Strategy', 'Index Name',
                         'Plan Rows', 'Total Cost', 'Startup Cost', 'Index Cond', 'Hash Cond', 'Join Filter', 'Filter')
    visible.transform_values! { |value| value.is_a?(String) ? value.gsub(/'(?:[^']|'')*'|\b[0-9]+(?:\.[0-9]+)?\b/, '?') : value }
    visible['Plans'] = node.fetch('Plans', []).map { |child| safe_scale_plan_node(child) }
    visible
  end

  def scale_request_diagnostic
    query_plan = scale_query_plan
    queries = []
    listener = lambda do |_name, started, finished, _id, payload|
      duration = (finished - started) * 1_000
      queries << scale_query_diagnostic(payload, duration) if duration >= 50 || payload[:exception]
    end
    timeout = ApplicationRecord.connection.select_value('SHOW statement_timeout')
    ActiveSupport::Notifications.subscribed(listener, 'sql.active_record') do
      get path, headers: headers, params: { page: 2 }
    end
    record_owned_scale_statistics
    { status: response.status, error: response.parsed_body['error'], statement_timeout: timeout, query_plan: query_plan,
      slow_queries: queries.max_by(8) { |query| query.fetch(:duration_ms) } }
  end

  before do |example|
    role.update!(permissions: role.permissions + ['jrc_contact_center_reports']) if example.metadata[:cc_owned_quality_scale]
    allow(JrcVoiceQuality::AnalysisMetricReader).to receive(:new).and_return(metric_reader)
    allow(metric_reader).to receive(:call) { |**arguments| metric_rows.slice(*arguments.fetch(:call_ids)) }
    metric_rows[record.external_unique_id] = metric_row(record.external_unique_id)
  end

  it 'uses the complete native period before pagination and keeps a zero quality score distinct from missing analyses' do
    account.update!(reporting_timezone: 'Brasilia')
    original_zone = Time.zone.tzinfo.identifier
    21.times do |index|
      additional = another_record(index)
      metric_rows[additional.external_unique_id] = metric_row(additional.external_unique_id, sentiment: 'negativo', score: 80) if index < 20
    end
    get path, headers: headers, params: { per_page: 2, page: 2 }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('period')).to include('timezone' => 'Brasilia', 'timezone_identifier' => 'America/Sao_Paulo')
    expect(Time.zone.tzinfo.identifier).to eq(original_zone)
    expect(response.parsed_body.fetch('items').length).to eq(2)
    expect(response.parsed_body.fetch('meta')).to include('total' => 22, 'page' => 2, 'pages' => 11)
    expect(response.parsed_body.fetch('quality_summary')).to include(
      'universe' => 22, 'analyzed' => 21, 'without_analysis' => 1,
      'counts' => { 'positivo' => 1, 'negativo' => 20, 'neutro' => 0 }
    )
    expect(metric_reader).to have_received(:call).with(account_id: account.id, call_ids: array_including(record.external_unique_id),
                                                       observed_before: a_kind_of(Time))
  end

  it 'uses one filtered universe for counts, segment selection, pagination and the native details identity' do
    negative = another_record(1)
    metric_rows[negative.external_unique_id] = metric_row(negative.external_unique_id, sentiment: 'negativo', score: 80)
    get path, headers: headers, params: { sentiment: 'negativo', status: 'answered', direction: 'inbound' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').sole).to include(
      'id' => negative.id.to_s, 'unique_id' => negative.external_unique_id,
      'quality' => hash_including('sentiment' => 'negativo', 'quality_score' => 80)
    )
    expect(response.parsed_body.dig('meta', 'total')).to eq(1)
    expect(response.parsed_body.dig('quality_summary', 'analyzed')).to eq(2)
    expect(response.parsed_body.dig('quality_summary', 'percentages', 'negativo')).to eq(50.0)
    expect(response.headers['Cache-Control']).to include('private', 'no-store')
  end

  it 'shows only the latest authorized human revision without replacing original sentiment or changing its denominator' do
    writer = JrcContactCenter::QualityReviewWrite.new(account: account, member: member)
    writer.call(record.id, review_values)
    writer.call(record.id, review_values.merge('expected_revision' => 1, 'request_id' => SecureRandom.uuid))
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').sole.fetch('quality')).to include(
      'human_review' => { 'revision' => 2 }, 'sentiment' => 'positivo', 'quality_score' => 0
    )
    expect(response.parsed_body.fetch('quality_summary')).to include(
      'analyzed' => 1, 'counts' => { 'positivo' => 1, 'neutro' => 0, 'negativo' => 0 },
      'percentages' => { 'positivo' => 100.0, 'neutro' => 0.0, 'negativo' => 0.0 }
    )
    expect(response.body).not_to include('SYNTHETIC private human summary', 'SYNTHETIC private human reason', 'original_analysis', 'reviewed_values')
    metric_rows.clear
    get path, headers: headers
    expect(response.parsed_body.fetch('items').sole.fetch('quality')).to eq(
      'available' => false, 'sentiment' => nil, 'quality_score' => nil, 'human_review' => { 'revision' => 2 }
    )
    expect(response.parsed_body.fetch('quality_summary')).to include('analyzed' => 0, 'without_analysis' => 1)
    role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
    get path, headers: headers
    expect([response.status, response.parsed_body.key?('items')]).to eq([401, false])
  end

  it 'hides the historical human revision after current coverage moves while retaining the authorized recording row' do
    JrcContactCenter::QualityReviewWrite.new(account: account, member: member).call(record.id, review_values)
    other = account.jrc_crm_business_units.create!(operating_company: company, code: 'B', name: 'SYNTHETIC other business')
    target = JrcContactCenter::Unit.create!(account: account, code: 'B', name: 'SYNTHETIC other unit', kind: 'sac',
                                            settings: { issuer_company_id: company.id, business_unit_id: other.id })
    other_queue = JrcContactCenter::Queue.create!(account: account, unit: target, code: 'B', name: 'SYNTHETIC other queue')
    JrcContactCenter::QueueMembership.create!(account: account, queue: other_queue, account_user: member)
    source_call.update!(current_unit: target, current_queue: other_queue)
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: company, business_unit: other,
                                                active: true, structure_managed: true)
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').sole).to include('id' => record.id.to_s, 'quality' => hash_including('human_review' => nil))
    expect(JrcContactCenter::QualityReviewRevision.where(account: account, recording: record).count).to eq(1)
    expect(response.body).not_to include('SYNTHETIC private human summary', 'SYNTHETIC private human reason')
  end

  it 'proves the complete five-thousand-row native cohort without replacing the denominator with a twenty-row page',
     :cc_owned_quality_scale do
    scale_cohort(4_999)
    diagnostic = scale_request_diagnostic
    expect(response).to have_http_status(:ok), diagnostic.to_json
    expect(response.parsed_body.fetch('items').length).to eq(20)
    expect(response.parsed_body.fetch('meta')).to include('page' => 2, 'total' => 5_000, 'pages' => 250)
    expect(response.parsed_body.fetch('quality_summary')).to include('universe' => 5_000, 'analyzed' => 1, 'without_analysis' => 4_999)

    # Reuse the existing native5000-row cohort and its prepared statistics.
    # A separate real HTTP session preserves the original quality response.
    export = ActionDispatch::Integration::Session.new(Rails.application)
    export.get "/api/v1/accounts/#{account.id}/jrc_contact_center/reports/recordings/export", headers: headers
    export_audited = Audited.audit_class.where(auditable: account, action: 'read').where("audited_changes ->> 'operation' = 'export'").exists?
    expect(export.response).to have_http_status(:unprocessable_entity)
    expect([export.response.parsed_body['error'], export.response.headers['X-Content-SHA256'], export_audited])
      .to eq(['recording_export_limit_exceeded', nil, false])
    proof = { sha: ENV.fetch('GITHUB_SHA'), account_id: account.id.to_s, synthetic: true,
              existing_native_cohort: 5000, production_export_limit: 1000, status: export.response.status,
              partial_CSV_or_success_audit: false, additional_CSV_scale_records_created: 0, browser_limit_proof: false,
              native_fixture_identity: scale_fixture_identity }
    File.write('/tmp/call-center-recording-export-scale.json', JSON.generate(proof))
  end

  it 'recalculates both the actual table and sentiment percentages for each authorized native queue' do
    second_queue = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'QUALITY-B', name: 'SYNTHETIC other quality queue')
    JrcContactCenter::QueueMembership.create!(account: account, queue: second_queue, account_user: member)
    negative = another_record(1, second_queue)
    metric_rows[negative.external_unique_id] = metric_row(negative.external_unique_id, sentiment: 'negativo')
    get path, headers: headers, params: { queue_id: queue.id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('quality_summary')).to include(
      'universe' => 1, 'analyzed' => 1,
      'percentages' => { 'positivo' => 100.0, 'neutro' => 0.0, 'negativo' => 0.0 }
    )
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    get path, headers: headers, params: { queue_id: second_queue.id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('quality_summary')).to include(
      'universe' => 1, 'analyzed' => 1,
      'percentages' => { 'positivo' => 0.0, 'neutro' => 0.0, 'negativo' => 100.0 }
    )
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([negative.id.to_s])
  end

  it 'does not infer positive or neutral when the configured source returned no analysis for an authorized call' do
    metric_rows.clear
    get path, headers: headers, params: { sentiment: 'without_analysis' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('quality_summary')).to include(
      'analyzed' => 0, 'without_analysis' => 1, 'quality_average' => nil,
      'percentages' => { 'positivo' => nil, 'neutro' => nil, 'negativo' => nil }
    )
    expect(response.parsed_body.fetch('items').sole.fetch('quality')).to eq(
      'available' => false, 'sentiment' => nil, 'quality_score' => nil, 'human_review' => nil
    )
  end

  it 'passes an explicitly empty verified cohort after native result filtering without widening the universe' do
    get path, headers: headers, params: { direction: 'outbound' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('quality_summary', 'universe')).to eq(0)
    expect(metric_reader).to have_received(:call).with(account_id: account.id, call_ids: [], observed_before: a_kind_of(Time))
    expect(response.parsed_body.fetch('items')).to be_empty
    expect(response.parsed_body.fetch('summary')).to eq(
      'total' => 0, 'duration_measured_count' => 0, 'duration_missing_count' => 0, 'duration_seconds' => nil, 'duration_unit' => 'seconds'
    )
  end

  it 'requires current independent recording-listen authority without an administrator fallback' do
    member.update!(role: :administrator)
    role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
    get path, headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(metric_reader).not_to have_received(:call)
    expect(response.body).not_to include(record.external_unique_id)
  end

  it 'rejects an authenticated user in another account despite supplied account, user, unit or provider identifiers' do
    foreign = create(:user, account: create(:account))
    get path, headers: foreign.create_new_auth_token, params: { user_id: actor.id, unit_id: unit.id, call_id: record.external_unique_id }
    expect(response).to have_http_status(:unauthorized)
    expect(metric_reader).not_to have_received(:call)
    expect(response.body).not_to include(record.external_unique_id)
  end

  it 'withdraws the entire report when listening permission is revoked during provider I/O' do
    allow(metric_reader).to receive(:call) do
      role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
      metric_rows
    end
    get path, headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('quality_summary')
    expect(response.body).not_to include(record.external_unique_id)
  end

  it 'withdraws the entire report when corporate coverage disappears during provider I/O' do
    allow(metric_reader).to receive(:call) do
      account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
      metric_rows
    end
    get path, headers: headers
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body).not_to have_key('items')
    expect(response.body).not_to include(record.external_unique_id)
  end

  it 'does not replace the authenticated actor with a different currently eligible user after membership reassignment during I/O' do
    allow(metric_reader).to receive(:call) do
      reassign_native_quality_member!
      metric_rows
    end
    get path, headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('quality_summary')
    expect(response.body).not_to include(record.external_unique_id)
  end

  it 'reports a source conflict when a recording or the native connection is replaced during provider I/O' do
    allow(metric_reader).to receive(:call) do
      integration.update!(pabx_password: 'SYNTHETIC-replaced-password')
      record.update!(synced_at: 1.second.from_now)
      metric_rows
    end
    get path, headers: headers
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('quality_summary_source_changed')
    expect(response.body).not_to include(record.external_unique_id, 'SYNTHETIC-replaced-password')
  end

  it 'leaves the native authority block before external I/O and never exposes credentials or transcripts' do
    inside_authority = false
    allow(JrcContactCenter::AuthorityTransaction).to receive(:call).and_wrap_original do |original, **options, &block|
      inside_authority = true
      original.call(**options, &block)
    ensure
      inside_authority = false
    end
    allow(metric_reader).to receive(:call) do
      expect(inside_authority).to be(false)
      metric_rows
    end
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to match(/payload_completo|texto_transcrito|recording_reference|pabx_password|service_role|analise_id/)
  end

  it 'returns an explicit unavailable response without a fabricated successful zero when the source fails' do
    allow(metric_reader).to receive(:call).and_raise(JrcVoiceQuality::PersistenceError.new('SYNTHETIC outage', code: :supabase_error))
    get path, headers: headers
    expect(response).to have_http_status(:service_unavailable)
    expect(response.parsed_body).not_to have_key('quality_summary')
    expect(response.body).not_to include('SYNTHETIC outage')
  end

  it 'refuses an over-limit cohort without contacting the source or returning a truncated sample' do
    stub_const('JrcContactCenter::RecordingQualityReport::MAX_RECORDS', 1)
    another_record(1)
    get path, headers: headers
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('quality_summary_range_too_large')
    expect(metric_reader).not_to have_received(:call)
    expect(response.parsed_body).not_to have_key('items')
  end

  it 'records a scoped read audit without copying the analysis body or source identifiers into the audit' do
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    audit = Audited.audit_class.where(associated: account, comment: 'jrc_contact_center_recording_access_v1').order(:id).last
    expect(audit.audited_changes).to include('operation' => 'quality_summary', 'record_ids' => [record.id.to_s])
    expect(audit.audited_changes.to_json).not_to include(record.external_unique_id, 'sentimento_cliente', 'nota_final')
  end

  [{ sentiment: 'critical' }, { sentiment: %w[positivo negativo] }, { sentiment: { value: 'positivo' } },
   { from: '2026-11-01', to: '2026-10-01' }, { status: 'arbitrary' }].each do |criteria|
    it "rejects invalid native report filters #{criteria.inspect} before provider I/O" do
      get path, headers: headers, params: criteria
      expect(response).to have_http_status(:unprocessable_entity)
      expect(metric_reader).not_to have_received(:call)
      expect(response.parsed_body).not_to have_key('quality_summary')
    end
  end

  context 'with a current authorized customer filter' do
    let(:contact) { create(:contact, account: account, master_company: company, name: 'SYNTHETIC quality customer') }

    before do
      account.enable_features!('jrc_customer_master')
      role.update!(permissions: role.permissions + ['contact_manage'])
      source_call.update!(contact: contact, company: company)
    end

    it 'uses the exact linked customer cohort for rows, denominators and the existing sentiment selector' do
      other = another_record('unlinked')
      other_call = JrcContactCenter::CallSession.find_by!(account: account, external_session_id: other.external_unique_id)
      other_call.update!(contact_id: nil, company_id: nil)
      metric_rows[other.external_unique_id] = metric_row(other.external_unique_id, sentiment: 'negativo', score: 80)
      get path, headers: headers, params: { contact_id: contact.id.to_s, sentiment: 'positivo' }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
      expect(response.parsed_body.fetch('quality_summary')).to include(
        'universe' => 1, 'analyzed' => 1, 'counts' => { 'positivo' => 1, 'neutro' => 0, 'negativo' => 0 },
        'percentages' => { 'positivo' => 100.0, 'neutro' => 0.0, 'negativo' => 0.0 }
      )
      expect(metric_reader).to have_received(:call).with(account_id: account.id, call_ids: [record.external_unique_id],
                                                         observed_before: a_kind_of(Time))
    end

    it 'withdraws metrics and table when directory permission is revoked during analysis I/O' do
      allow(metric_reader).to receive(:call) do
        role.update!(permissions: role.permissions - ['contact_manage'])
        metric_rows
      end
      get path, headers: headers, params: { contact_id: contact.id.to_s }
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).not_to have_key('quality_summary')
      expect(response.parsed_body).not_to have_key('items')
    end

    it 'withdraws the report when the selected customer leaves current directory coverage during analysis I/O' do
      hidden_company = account.master_companies.create!(name: 'SYNTHETIC changed customer coverage', relationship_type: 'internal')
      allow(metric_reader).to receive(:call) do
        contact.update!(master_company: hidden_company)
        metric_rows
      end
      get path, headers: headers, params: { contact_id: contact.id.to_s }
      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).not_to have_key('quality_summary')
      expect(response.parsed_body).not_to have_key('items')
    end
  end
end
