# frozen_string_literal: true

require_relative 'owned_recording_media'
require_relative 'owned_quality_read_state'

# Only the remote analysis read is synthetic. Native auth, exact recording/call correlation, SQL revisions and audits remain real.
# Loaded by the alternate owned Rack entry only, never by the application or a production initializer.
module SyntheticRecordedCallQuality
  def self.install!
    SyntheticRecordedCallMedia.validate_environment!
    JrcVoiceQuality::SupabaseClient.prepend(Source)
    JrcVoiceQuality::AnalysisMetricReader.prepend(MetricSource)
    JrcVoiceQuality::CallProcessingReader.prepend(ProcessingSource)
  end

  def self.analysis(account_id, call_id)
    account, marker, record = owned_record(account_id, external_unique_id: call_id)
    state = SyntheticRecordedCallQualityReadState.read(account, record, marker)
    return if %w[absent processando erro concluido].include?(state)
    raise JrcVoiceQuality::PersistenceError.new('SYNTHETIC source unavailable', code: :supabase_error) if state == 'unavailable'

    factor_source(source(record), account, record, state)
  end

  def self.owned_record(account_id, selector)
    SyntheticRecordedCallMedia.validate_environment!
    account = Account.find(account_id)
    marker = SyntheticRecordedCallMedia.control!(account)
    record = TelephonyCallRecord.where(account: account, id: marker.fetch('record_ids')).where(selector).sole
    valid = record.provider == Pabx::Settings::PROVIDER && record.external_tenant == '8' &&
            record.external_unique_id.start_with?("synthetic-recording-#{marker.fetch('nonce')}-")
    raise 'Only the exact owned native analysis source is available' unless valid

    JrcContactCenter::CallSession.where(account: account, provider: Pabx::Settings::PROVIDER, external_session_id: record.external_unique_id).sole
    [account, marker, record]
  end

  def self.source(record)
    result = {
      'id' => "SYNTHETIC-analysis-#{record.id}", 'chamada_id' => "SYNTHETIC-original-#{record.id}", 'call_id' => record.external_unique_id,
      'status' => 'completed', 'sentimento_cliente' => 'positivo', 'classificacao_ligacao' => 'excelente', 'nota_final' => 0,
      'confianca_transcricao' => nil, 'resumo_conversa' => 'SYNTHETIC original immutable summary',
      'alerta_supervisao' => true, 'motivo_alerta' => 'SYNTHETIC explicit source signal independent of sentiment',
      'texto_transcrito' => 'SYNTHETIC original transcript never changed', 'created_at' => '2026-11-26T12:00:00Z',
      'payload_completo' => { 'assuntos_abordados' => ['SYNTHETIC service'], 'oportunidades_melhoria' => ['SYNTHETIC suggestion only'],
                              'confianca_analise' => 'baixa' }
    }
    # Only the existing second history fixture has explicit synthetic model metadata.
    # The original UI-correction fixture keeps its honest legacy unknown model.
    if record.external_unique_id.end_with?('-extra-01')
      JrcVoiceQuality::AnalysisProvenance.attach!(analysis: result.fetch('payload_completo'),
                                                  response: { 'model' => 'synthetic-provider-response-model' })
    end
    timed_source(result, record)
  end

  # Explicit owned upstream states only; native API authorization and persistence are untouched.
  def self.factor_source(result, account, record, state)
    return result unless %w[factors_reported factors_empty factors_invalid].include?(state)

    payload = result.fetch('payload_completo')
    rows = [{ 'text' => 'SYNTHETIC explicit original factor', 'evidence' => 'original transcript', 'impact' => 'positivo' }]
    payload['fatores_sentimento'] = state == 'factors_empty' ? [] : rows
    payload.fetch('fatores_sentimento').sole['evidence'] = 'SYNTHETIC foreign quote' if state == 'factors_invalid'
    JrcVoiceQuality::SentimentFactors.attach!(analysis: payload, account_id: account.id, call_id: record.external_unique_id,
                                              text: result.fetch('texto_transcrito'))
    result
  end

  # One distinct owned source supplies explicit timings for its exact existing
  # ninety-second WAV. No timestamps are inferred for the original untimed source.
  def self.timed_source(result, record)
    return result unless record.external_unique_id.end_with?('-extra-20')

    payload = { 'duration' => 90, 'segments' => [
      { 'id' => 0, 'start' => 0, 'end' => 40, 'text' => 'SYNTHETIC original', 'speaker' => 'SYNTHETIC agent' },
      { 'id' => 1, 'start' => 85, 'end' => 89.9, 'text' => 'transcript never changed', 'speaker' => 'SYNTHETIC customer' }
    ] }
    timing = JrcVoiceQuality::TranscriptionTiming.capture(
      payload: payload, text: result.fetch('texto_transcrito'), model: 'whisper-1', call_id: record.external_unique_id,
      audio_sha256: Digest::SHA256.hexdigest(SyntheticRecordedCallMedia.for_record(record))
    )
    result.fetch('payload_completo')[JrcVoiceQuality::TranscriptionTiming::KEY] = timing
    segment_source(result, timing)
  end

  def self.segment_source(result, timing)
    analysis = result.fetch('payload_completo')
    analysis[JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY] = [
      { 'segment_id' => '0', 'sentimento' => 'negativo', 'confianca' => 'media' },
      { 'segment_id' => '1', 'sentimento' => 'critico', 'confianca' => 'baixa' }
    ]
    JrcVoiceQuality::AnalysisProvenance.attach!(analysis: analysis, response: { 'model' => 'synthetic-segment-response-model' })
    JrcVoiceQuality::SegmentSentiment.attach!(analysis: analysis, timing: timing, call_id: result.fetch('call_id'),
                                              text: result.fetch('texto_transcrito'))
    result
  end

  # Same explicitly synthetic original source as the existing detail dialog.
  # Only provider I/O is substituted; full native scopes, SQL pagination and
  # authority revalidation are exercised by the real report controller.
  def self.metrics(account_id:, call_ids:, observed_before:)
    SyntheticRecordedCallMedia.validate_environment!
    SyntheticRecordedCallMedia.control!(Account.find(account_id))
    valid = call_ids.is_a?(Array) && call_ids.length <= 5_000 && observed_before.is_a?(Time)
    raise 'Exact owned metric request required' unless valid

    call_ids.each_with_object({}) do |id, result|
      row = analysis(account_id, id)
      next if row.nil?

      raise 'Owned metric cutoff required' if Time.iso8601(row.fetch('created_at')) > observed_before

      result[id] = {
        'account_id' => account_id, 'call_id' => id, 'analise_id' => row.fetch('id'),
        'analise_criada_em' => row.fetch('created_at'), 'sentimento_cliente' => row.fetch('sentimento_cliente'),
        'sentimento_atendente' => nil, 'nota_final' => row.fetch('nota_final')
      }
    end
  end

  module MetricSource
    def call(account_id:, call_ids:, observed_before:)
      SyntheticRecordedCallQuality.metrics(account_id: account_id, call_ids: call_ids, observed_before: observed_before)
    end
  end

  module Source
    def find_analysis(account_id:, call_id:)
      SyntheticRecordedCallQuality.analysis(account_id, call_id)
    end
  end

  module ProcessingSource
    def call(account_id:, call_id:)
      account, marker, record = SyntheticRecordedCallQuality.owned_record(account_id, external_unique_id: call_id)
      state = SyntheticRecordedCallQualityReadState.read(account, record, marker)
      JrcVoiceQuality::CallProcessingReader::STATES.include?(state) ? state : nil
    end
  end
end
