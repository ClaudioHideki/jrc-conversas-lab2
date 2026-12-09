# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Native authorized original recording transcript', :pabx do
  include_context 'with native authorized quality review source'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/quality_review/transcript" }
  let(:headers) { actor.create_new_auth_token }
  let(:audit_rows) do
    Audited.audit_class.where(auditable: record, associated: account, comment: JrcContactCenter::RecordingAudit::COMMENTS.first)
  end

  context 'when the native analysis preserves audio-bound segment timestamps' do
    let(:timing) do
      JrcVoiceQuality::TranscriptionTiming.capture(
        payload: { 'duration' => 8.5, 'segments' => [
          { 'id' => 'seg_001', 'start' => 0.2, 'end' => 7.9, 'text' => 'SYNTHETIC original transcript', 'speaker' => 'A' }
        ] },
        text: analysis.fetch(:texto_transcrito), model: 'gpt-4o-transcribe-diarize',
        call_id: record.external_unique_id, audio_sha256: 'b' * 64
      )
    end

    before { analysis.fetch(:payload_completo)[JrcVoiceQuality::TranscriptionTiming::KEY] = timing }

    context 'with text-estimated segment sentiment from the same immutable source' do
      before do
        payload = analysis.fetch(:payload_completo)
        payload[JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY] = [
          { 'segment_id' => 'seg_001', 'sentimento' => 'critico', 'confianca' => 'baixa' }
        ]
        JrcVoiceQuality::SegmentSentiment.attach!(analysis: payload, timing: timing,
                                                  call_id: record.external_unique_id, text: analysis.fetch(:texto_transcrito))
      end

      it 'returns bound estimates separately from aggregate sentiment with only the authorized metadata audit' do
        original = analysis.deep_dup
        get path, headers: headers, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include('segment_sentiment_status' => 'provided', 'segments' => timing.fetch('segments'))
        expect(response.parsed_body.fetch('segment_sentiments')).to eq(
          [{ 'segment_id' => 'seg_001', 'sentiment' => 'critico', 'confidence' => 'baixa' }]
        )
        expect(response.parsed_body.fetch('segment_sentiment_source')).to include(
          'call_id' => record.external_unique_id, 'audio_sha256' => timing.fetch('audio_sha256'), 'model' => nil
        )
        expect(analysis).to eq(original).and include(sentimento_cliente: 'positivo')
        expect(audit_rows.sole.audited_changes.to_json).not_to include('segment_sentiments', 'SYNTHETIC original transcript')
        expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
      end

      it 'refuses cross-call, stale-timing and malformed stored estimates without leaking the fetched text or writing an audit' do
        original = analysis.fetch(:payload_completo).fetch(JrcVoiceQuality::SegmentSentiment::KEY).deep_dup
        [{ 'call_id' => 'SYNTHETIC foreign' }, { 'timing_sha256' => 'c' * 64 }, { 'estimates' => false }].each do |change|
          analysis.fetch(:payload_completo)[JrcVoiceQuality::SegmentSentiment::KEY] = original.merge(change)
          get path, headers: headers, as: :json
          expect(response).to have_http_status(:unprocessable_entity)
          expect(response.parsed_body).to eq('contract_version' => 1, 'account_id' => account.id.to_s,
                                            'error' => 'quality_analysis_source_unavailable')
          expect(response.body).not_to include('SYNTHETIC original transcript', 'segment_sentiments')
        end
        expect(audit_rows).to be_empty
      end

      it 'withdraws already fetched segment estimates when listening authority is revoked during I/O' do
        allow(provider).to receive(:find_analysis) do
          role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
          analysis
        end
        get path, headers: headers, as: :json
        expect(response).to have_http_status(:unauthorized)
        expect(response.body).not_to include('segment_sentiments', 'SYNTHETIC original transcript')
        expect(audit_rows).to be_empty
      end

      it 'blocks the segment-bearing source before provider I/O for a foreign account or revoked business-unit coverage' do
        expect(provider).not_to receive(:find_analysis)
        foreign = create(:account)
        get path.sub("accounts/#{account.id}", "accounts/#{foreign.id}"), headers: headers, as: :json
        expect(response).to have_http_status(:unauthorized)
        account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
        get path, headers: headers, as: :json
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include('segment_sentiments', 'SYNTHETIC original transcript')
        expect(audit_rows).to be_empty
      end
    end

    it 'returns only the supplied timestamps and matching audio identity without fetching media or modifying the original' do
      original = Marshal.load(Marshal.dump(analysis))
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include(
        'text' => analysis.fetch(:texto_transcrito), 'segments' => timing.fetch('segments'),
        'temporal_alignment' => 'native_source_timestamps', 'timing_schema_version' => 1,
        'duration_seconds' => 8.5, 'audio_sha256' => 'b' * 64
      )
      expect(response.body).not_to include(record.recording_reference, 'synthetic-password')
      expect(audit_rows.sole.audited_changes.to_json).not_to include('SYNTHETIC original transcript', 'b' * 64)
      expect(analysis).to eq(original)
    end

    it 'refuses timestamps after the original transcript changes without a corresponding source digest' do
      analysis[:texto_transcrito] = 'SYNTHETIC changed original'
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body.fetch('error')).to eq('quality_analysis_source_unavailable')
      expect(response.body).not_to include('SYNTHETIC changed original', 'b' * 64)
      expect(audit_rows).to be_empty
    end

    it 'refuses timings copied from another call even with a matching transcript digest' do
      timing['call_id'] = 'SYNTHETIC-foreign-call'
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).not_to include('SYNTHETIC original transcript', 'SYNTHETIC-foreign-call')
      expect(audit_rows).to be_empty
    end

    it 'does not disclose fetched timestamps after listening rights are withdrawn during source I/O' do
      allow(provider).to receive(:find_analysis) do
        role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
        analysis
      end
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(response.body).not_to include('SYNTHETIC original transcript', 'b' * 64)
      expect(audit_rows).to be_empty
    end
  end

  it 'distinguishes a bounded storage omission from a source that never supplied timestamps' do
    analysis.fetch(:payload_completo)[JrcVoiceQuality::TranscriptionTiming::OMISSION_KEY] = 'snapshot_size_limit'
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('text' => analysis.fetch(:texto_transcrito), 'segments' => [],
                                            'temporal_alignment' => 'not_available_within_source_limit')
  end

  it 'returns the unchanged original only after native authorization and writes a scoped metadata-only read receipt' do
    original = Marshal.load(Marshal.dump(analysis))
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('account_id' => account.id.to_s, 'recording_id' => record.id.to_s,
                                            'call_session_id' => source_call.id.to_s, 'call_id' => record.external_unique_id,
                                            'text' => 'SYNTHETIC original transcript', 'segments' => [],
                                            'temporal_alignment' => 'not_supplied_by_native_source')
    expect(response.parsed_body.fetch('source_sha256')).to match(/\A[0-9a-f]{64}\z/)
    expect(response.headers.fetch('Cache-Control')).to include('private', 'no-store')
    expect(response.body).not_to include(record.recording_reference, 'synthetic-password')
    expect(analysis).to eq(original)
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'keeps the read audit scoped and free of private transcript text without adding a human correction' do
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    audit = audit_rows.sole
    expect(audit.user_id).to eq(actor.id)
    expect(audit.audited_changes).to include('operation' => 'transcript', 'call_session_id' => source_call.id.to_s)
    expect(audit.audited_changes.fetch('cc_scope').fetch('after')).to include('unit_id' => unit.id.to_s, 'queue_id' => queue.id.to_s)
    expect(audit.audited_changes.to_json).not_to include('SYNTHETIC original transcript')
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end

  it 'requires listening authority independently of human-review or administrator status and never grants permissions' do
    role.update!(permissions: recording_rights)
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    member.update!(role: :administrator)
    role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include('SYNTHETIC original transcript')
    expect(audit_rows.count).to eq(1)
  end

  it 'rejects foreign accounts and out-of-unit recordings before querying the remote analysis source' do
    expect(provider).not_to receive(:find_analysis)
    foreign = create(:account)
    get path.sub("accounts/#{account.id}", "accounts/#{foreign.id}"), headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include('SYNTHETIC original transcript')
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include('SYNTHETIC original transcript')
    expect(audit_rows).to be_empty
  end

  it 'revalidates current listening authority after analysis I/O and does not disclose the already fetched original' do
    allow(provider).to receive(:find_analysis) do
      role.update!(permissions: recording_rights - ['jrc_contact_center_recordings_listen'])
      analysis
    end
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include('SYNTHETIC original transcript')
    expect(audit_rows).to be_empty
  end

  it 'distinguishes an absent transcript from malformed source data without manufacturing dialogue or timestamps' do
    allow(provider).to receive(:find_analysis).and_return(analysis.merge(texto_transcrito: nil))
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('text' => nil, 'segments' => [])
    allow(provider).to receive(:find_analysis).and_return(analysis.merge(texto_transcrito: ['SYNTHETIC malformed']))
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('quality_analysis_source_unavailable')
    allow(provider).to receive(:find_analysis).and_return(nil)
    get path, headers: headers, as: :json
    expect(response).to have_attributes(
      status: 422, parsed_body: { 'contract_version' => 1, 'account_id' => account.id.to_s, 'error' => 'quality_analysis_not_available' }
    )
    expect(response.body).not_to include('text', 'segments', 'SYNTHETIC original transcript')
    expect(audit_rows.count).to eq(1)
  end

  it 'keeps source outages explicit and does not infer text from the reviewed summary or provider errors' do
    [JrcVoiceQuality::ConfigurationError, JrcVoiceQuality::PersistenceError].each do |error|
      allow(provider).to receive(:find_analysis).and_raise(error.new('SYNTHETIC private source configuration'))
      get path, headers: headers, as: :json
      expect(response).to have_http_status(:service_unavailable)
      expect(response.parsed_body).to eq('error' => 'quality_analysis_source_unavailable')
      expect(response.body).not_to include('SYNTHETIC private source configuration')
    end
    expect(audit_rows).to be_empty
  end

  it 'reads the authorized original without fetching audio or creating provider commands when media is unavailable' do
    expect(Pabx::Client).not_to receive(:new)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('text')).to eq('SYNTHETIC original transcript')
    expect(response.parsed_body).not_to have_key('media_url')
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'fails closed before rendering transcript when PostgreSQL rejects its native read audit' do
    headers
    name = "cc_synthetic_transcript_audit_#{Integer(account.id)}"
    condition = "associated_id <> #{Integer(account.id)} OR COALESCE(audited_changes ->> 'operation', '') <> 'transcript'"
    ApplicationRecord.connection.add_check_constraint(:audits, condition, name: name)
    violations = []
    observer = lambda do |*args|
      failure = args.last[:exception_object]
      failure = failure.cause while failure && !failure.is_a?(PG::CheckViolation)
      violations << failure.result.error_field(PG::Result::PG_DIAG_CONSTRAINT_NAME) if failure
    end
    ActiveSupport::Notifications.subscribed(observer, 'sql.active_record') do
      expect do
        ApplicationRecord.transaction(requires_new: true) { get path, headers: headers, as: :json }
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
    expect(violations).to eq([name])
    expect(audit_rows).to be_empty
    expect(JrcContactCenter::QualityReviewRevision.where(account: account)).to be_empty
  end
end
