# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Native recorded-call human quality reviews', :pabx do
  include_context 'with native authorized quality processing state'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/quality_review" }
  let(:headers) { actor.create_new_auth_token }
  let(:snapshot) { JrcContactCenter::QualityAnalysisSnapshot.new(analysis: analysis, authorized_call_id: record.external_unique_id) }
  let(:values) do
    { 'classification' => 'negative', 'adjusted_summary' => 'SYNTHETIC reviewed summary', 'adjusted_themes' => ['SYNTHETIC followup'],
      'recommendation_ids' => [], 'justification' => 'SYNTHETIC human reason', 'expected_revision' => 0,
      'expected_source_sha256' => snapshot.sha256, 'request_id' => SecureRandom.uuid }
  end

  it 'returns the authorized immutable source with honest missing model/confidence and a real zero quality score' do
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('account_id' => account.id.to_s, 'recording_id' => record.id.to_s, 'revision' => 0, 'can_review' => true)
    expect(response.parsed_body.fetch('original')).to include(
      'nota_final' => 0, 'model' => nil, 'sentiment_confidence' => nil, 'analysis_confidence' => nil
    )
    expect(response.body).not_to include(record.recording_reference, 'SYNTHETIC original transcript', 'synthetic-password')
    expect(response.headers.fetch('Cache-Control')).to include('no-store')
  end

  it 'preserves the source-reported model in the immutable native review without inventing confidence or changing the source' do
    JrcVoiceQuality::AnalysisProvenance.attach!(analysis: analysis.fetch(:payload_completo), response: { 'model' => 'synthetic-reported-model' })
    analysis.fetch(:payload_completo)['confianca_analise'] = 'baixa'
    original_source = analysis.deep_dup
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('original')).to include(
      'model' => 'synthetic-reported-model', 'model_provenance' => 'provider_response',
      'sentiment_confidence' => nil, 'analysis_confidence' => 'baixa'
    )

    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:ok)
    persisted = JrcContactCenter::QualityReviewRevision.where(account: account).sole
    expect(persisted.original_analysis).to include('model' => 'synthetic-reported-model', 'model_provenance' => 'provider_response')
    expect(persisted.original_analysis.fetch('analysis_confidence')).to eq('baixa')
    get path, headers: headers, as: :json
    expect(response.parsed_body.fetch('latest_review').fetch('original')).to eq(persisted.original_analysis)
    expect(analysis).to eq(original_source)
  end

  it 'does not infer analysis confidence from malformed values, transcript confidence or quality score' do
    [nil, false, 0.9, 'BAIXA', '<script>SYNTHETIC confidence</script>', 'alta', 'media'].each do |value|
      analysis.fetch(:payload_completo)['confianca_analise'] = value
      analysis[:confianca_transcricao] = 'alta'
      original_source = analysis.deep_dup
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      confidence = %w[alta media].include?(value) ? value : nil
      expect(response.parsed_body.fetch('original')).to include('analysis_confidence' => confidence, 'sentiment_confidence' => nil, 'nota_final' => 0)
      expect(analysis).to eq(original_source)
    end
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'persists the explicit correction through the authenticated API and reads it again without replacing its source' do
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:ok)
    item = response.parsed_body.fetch('item')
    expect(item).to include('origin' => 'human', 'revision' => 1, 'actor_id' => actor.id.to_s)
    get path, headers: headers, as: :json
    expect(response.parsed_body.fetch('latest_review')).to eq(item)
    expect(response.parsed_body.fetch('original').fetch('sentimento_cliente')).to eq('positivo')
    expect(response.parsed_body.fetch('latest_review').fetch('values').fetch('classification')).to eq('negative')
  end

  it 'allows authorized source reading but rejects correction without the independent current review permission' do
    role.update!(permissions: recording_rights)
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('can_review')).to be(false)
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'does not infer correction authority from native administrator role or unrelated existing permissions' do
    member.update!(role: :administrator)
    role.update!(permissions: recording_rights)
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'rejects foreign accounts and forbids changing the actor or operational scope in the review envelope' do
    analysis[:alerta_supervisao] = true
    analysis[:motivo_alerta] = 'SYNTHETIC restricted supervision signal'
    foreign = create(:account)
    get path.sub("accounts/#{account.id}", "accounts/#{foreign.id}"), headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('original')
    expect(response.body).not_to include('SYNTHETIC restricted supervision signal')
    post path, headers: headers, params: { quality_review: values.merge('account_id' => foreign.id, 'user_id' => actor.id) }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'rejects malformed envelopes and returns a specific missing-justification error without a partial write' do
    [[{ 'unexpected' => 'SYNTHETIC array' }], 'SYNTHETIC scalar', true].each do |input|
      post path, headers: headers, params: { quality_review: input }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
    end
    post path, headers: headers, params: { quality_review: values.merge('justification' => '') }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('quality_review_justification_required')
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'reports an unavailable native personal recording source without consulting Nico or exposing a provider exception' do
    account.sip_credentials.find_by!(user: actor).update!(enabled: false, history_enabled: false)
    expect(provider).not_to receive(:find_analysis)
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:service_unavailable)
    expect(response.parsed_body).to eq('error' => 'quality_analysis_source_unavailable')
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'reports absent or unconfigured original analysis without inventing a classification, inference or human revision' do
    [JrcVoiceQuality::ConfigurationError, JrcVoiceQuality::PersistenceError].each do |error|
      allow(provider).to receive(:find_analysis).and_raise(error.new('SYNTHETIC private configuration'))
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:service_unavailable)
      expect(response.parsed_body).to eq('error' => 'quality_analysis_source_unavailable')
      expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
    end
    allow(provider).to receive(:find_analysis).and_return(nil)
    get path, headers: headers, as: :json
    expect(response).to have_attributes(status: 422, parsed_body: include('error' => 'quality_analysis_not_available'))
    expect(response.parsed_body).not_to have_key('original')
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_attributes(status: 422, parsed_body: include('error' => 'quality_analysis_not_available'))
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'returns conflict for a competing revision and retains both the original inference and the accepted history' do
    post path, headers: headers, params: { quality_review: values }, as: :json
    first = response.parsed_body.fetch('item')
    post path, headers: headers, params: { quality_review: values.merge('request_id' => SecureRandom.uuid) }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('quality_review_revision_changed')
    expect(JrcContactCenter::QualityReviewRevision.where(account: account).pluck(:id)).to eq([first.fetch('id').to_i])
  end

  it 'reads paginated immutable history through current local recording authority even while the remote analysis is unavailable' do
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:ok)
    allow(provider).to receive(:find_analysis).and_raise(JrcVoiceQuality::PersistenceError.new('SYNTHETIC unavailable', code: :supabase_error))
    get "#{path}/history", headers: headers, params: { page: 1, per_page: 1 }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('meta')).to include('page' => 1, 'per_page' => 1, 'total' => 1)
    expect(response.parsed_body).to include('recording_id' => record.id.to_s, 'timezone' => Time.zone.tzinfo.name)
    expect(response.parsed_body.fetch('items').sole.fetch('origin')).to eq('human')
    role.update!(permissions: %w[jrc_contact_center_view jrc_contact_center_recordings_view])
    get "#{path}/history", headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'does not show another historical unit after the native call and current coverage move to a new authorized unit' do
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:ok)
    other = account.jrc_crm_business_units.create!(operating_company: company, code: 'B', name: 'SYNTHETIC other business')
    target = JrcContactCenter::Unit.create!(account: account, code: 'B', name: 'SYNTHETIC other unit', kind: 'sac',
                                            settings: { issuer_company_id: company.id, business_unit_id: other.id })
    other_queue = JrcContactCenter::Queue.create!(account: account, unit: target, code: 'B', name: 'SYNTHETIC other queue')
    JrcContactCenter::QueueMembership.create!(account: account, queue: other_queue, account_user: member)
    source_call.update!(current_unit: target, current_queue: other_queue)
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: company, business_unit: other,
                                                active: true, structure_managed: true)
    get "#{path}/history", headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    get path, headers: headers, as: :json
    expect(response.parsed_body).to include('revision' => 1, 'latest_review' => nil)
    expect(response.body).not_to include('SYNTHETIC human reason', 'SYNTHETIC reviewed summary')
  end

  it 'does not use a later authorized recording link to grant access to a different former native call' do
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:ok)
    other_call = JrcContactCenter::CallSession.create!(account: account, provider: Pabx::Settings::PROVIDER,
                                                       external_session_id: 'SYNTHETIC-rebound-call', correlation_id: 'SYNTHETIC-rebound-origin',
                                                       current_unit: unit, current_queue: queue, direction: 'inbound', status: 'ended',
                                                       started_at: source_call.started_at, ended_at: source_call.ended_at)
    JrcContactCenter::CallLeg.create!(account: account, call_session: other_call, account_user: member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: other_call.started_at, ended_at: other_call.ended_at)
    JrcContactCenter::CallLeg.where(account: account, call_session: source_call).find_each { |leg| leg.update!(account_user: nil) }
    record.update!(external_unique_id: other_call.external_session_id)
    get "#{path}/history", headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    expect(JrcContactCenter::QualityReviewRevision.where(account: account).count).to eq(1)
    expect(response.body).not_to include('SYNTHETIC human reason', 'SYNTHETIC reviewed summary')
  end

  it 'returns the actual supervision flag and reason separately from positive sentiment and real quality zero' do
    analysis[:alerta_supervisao] = true
    analysis[:motivo_alerta] = 'SYNTHETIC explicit source signal'
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('original')).to include('sentimento_cliente' => 'positivo', 'nota_final' => 0,
                                                              'alerta_supervisao' => true, 'motivo_alerta' => analysis[:motivo_alerta])
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'does not turn negative sentiment into an alert when the source explicitly supplies false' do
    analysis[:sentimento_cliente] = 'negativo'
    analysis[:alerta_supervisao] = false
    analysis[:motivo_alerta] = nil
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('original')).to include('sentimento_cliente' => 'negativo', 'alerta_supervisao' => false,
                                                              'motivo_alerta' => nil)
  end

  it 'preserves absent legacy supervision fields instead of inventing a negative boolean value' do
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('original')).not_to have_key('alerta_supervisao')
    expect(response.parsed_body.fetch('original')).not_to have_key('motivo_alerta')
  end

  it 'retains the original supervision evidence in an immutable revision independently of a human sentiment correction' do
    analysis[:alerta_supervisao] = true
    analysis[:motivo_alerta] = 'SYNTHETIC source reason retained after correction'
    post path, headers: headers, params: { quality_review: values }, as: :json
    expect(response).to have_http_status(:ok)
    row = JrcContactCenter::QualityReviewRevision.where(account: account).sole
    expect(row.original_analysis).to include('sentimento_cliente' => 'positivo', 'alerta_supervisao' => true,
                                             'motivo_alerta' => analysis[:motivo_alerta])
    expect(row.reviewed_values.fetch('classification')).to eq('negative')
  end

  it 'shows explicit native processing failure and completion states without manufacturing an original analysis or review' do
    allow(provider).to receive(:find_analysis).and_return(nil)
    %w[processando erro concluido].each do |state|
      allow(processing_reader).to receive(:call).and_return(state)
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body).to eq(
        'contract_version' => 1, 'account_id' => account.id.to_s, 'recording_id' => record.id.to_s,
        'error' => 'quality_analysis_not_available', 'processing_state' => state
      )
    end
    expect(processing_reader).to have_received(:call).with(account_id: account.id, call_id: record.external_unique_id).exactly(3).times
    counts = [JrcContactCenter::QualityReviewRevision.where(account: account).count, JrcContactCenter::Command.where(account: account).count]
    expect(counts).to eq([0, 0])
  end

  it 'keeps an unreported processing state distinct from a pending analysis' do
    allow(provider).to receive(:find_analysis).and_return(nil)
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body).to include('error' => 'quality_analysis_not_available', 'processing_state' => 'not_reported')
    expect(response.parsed_body).not_to have_key('original')
    expect(response.parsed_body).not_to have_key('can_review')
  end

  it 'withdraws processing metadata when listening authority is revoked during its source read' do
    allow(provider).to receive(:find_analysis).and_return(nil)
    allow(processing_reader).to receive(:call) do
      role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
      'erro'
    end
    get path, headers: headers, as: :json
    expect(response.status).to eq(401)
    expect(response.parsed_body).not_to have_key('processing_state')
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'reports a processing source failure without rendering private provider details or automatically retrying' do
    allow(provider).to receive(:find_analysis).and_return(nil)
    allow(processing_reader).to receive(:call).and_raise(
      JrcVoiceQuality::PersistenceError.new('SYNTHETIC private processing failure', code: :supabase_error)
    )
    get path, headers: headers, as: :json
    expect(response).to have_attributes(status: 503, parsed_body: { 'error' => 'quality_analysis_source_unavailable' })
    expect(response.body).not_to include('SYNTHETIC private processing failure')
    expect(processing_reader).to have_received(:call).once
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  context 'with original transcript-supported sentiment factors' do
    let(:factor) { { 'text' => 'SYNTHETIC confirmação de prazo', 'evidence' => 'original transcript', 'impact' => 'positivo' } }

    before do
      payload = analysis.fetch(:payload_completo)
      payload['fatores_sentimento'] = [factor.deep_dup]
      JrcVoiceQuality::SentimentFactors.attach!(analysis: payload, account_id: account.id,
                                                call_id: record.external_unique_id, text: analysis.fetch(:texto_transcrito))
    end

    it 'returns the currently authorized estimates without raw quotes, transcript or credentials' do
      original = analysis.deep_dup
      digest = snapshot.sha256
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      factors = response.parsed_body.fetch('original').fetch('sentiment_factors')
      expect(factors).to include('state' => 'reported')
      expect(factors.fetch('items').sole).to include('text' => factor.fetch('text'), 'impact' => 'positivo')
      expect(factors.fetch('items').sole.keys).to contain_exactly('id', 'text', 'impact')
      expect(response.body).not_to include('original transcript', 'evidence', record.recording_reference)
      expect([analysis, snapshot.sha256]).to eq([original, digest])
    end

    it 'persists the same original estimates in the immutable human revision without rewriting provider data' do
      original = analysis.deep_dup
      get path, headers: headers, as: :json
      expected = response.parsed_body.fetch('original').fetch('sentiment_factors')
      post path, headers: headers, params: { quality_review: values }, as: :json
      expect(response).to have_http_status(:ok)
      row = JrcContactCenter::QualityReviewRevision.where(account: account).sole
      expect(row.original_analysis.fetch('sentiment_factors')).to eq(expected)
      analysis.fetch(:payload_completo).fetch('fatores_sentimento').sole['text'] = 'SYNTHETIC changed upstream inference'
      get path, headers: headers, as: :json
      expect(response.parsed_body.fetch('original').fetch('sentiment_factors').fetch('state')).to eq('unavailable')
      expect(response.parsed_body.fetch('latest_review').fetch('original').fetch('sentiment_factors')).to eq(expected)
      expect(row.reload.original_analysis.fetch('sentiment_factors')).to eq(expected)
      expect(original.fetch(:payload_completo).fetch('fatores_sentimento').sole).to eq(factor)
    end

    it 'does not expose sealed estimates after current listening authority is revoked during source I/O' do
      allow(provider).to receive(:find_analysis) do
        role.update!(permissions: ['jrc_contact_center_view'])
        analysis
      end
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(response.body).not_to include(factor.fetch('text'), 'sentiment_factors', 'original transcript')
      expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
    end

    it 'does not use a different account factor binding or a malformed field to suppress the authorized original summary' do
      analysis.fetch(:payload_completo).fetch(JrcVoiceQuality::SentimentFactors::KEY)['account_id'] = (account.id + 1).to_s
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      original = response.parsed_body.fetch('original')
      expect(original.fetch('sentiment_factors')).to eq('schema_version' => 1, 'state' => 'unavailable', 'items' => nil)
      expect(original.fetch('resumo_conversa')).to eq(analysis.fetch(:resumo_conversa))
      expect(response.body).not_to include(factor.fetch('text'))
    end
  end

  it 'keeps legacy source fingerprints unchanged while explicitly distinguishing absent original factors' do
    original = analysis.deep_dup
    digest = snapshot.sha256
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('source_sha256')).to eq(digest)
    expect(response.parsed_body.fetch('original').fetch('sentiment_factors'))
      .to eq('schema_version' => 1, 'state' => 'not_reported', 'items' => nil)
    expect([analysis, snapshot.sha256]).to eq([original, digest])
    expect(analysis.fetch(:payload_completo)).not_to have_key(JrcVoiceQuality::SentimentFactors::KEY)
  end
end
