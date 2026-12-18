# frozen_string_literal: true

require 'digest'
require 'json'
require 'faraday/multipart'

# Timing comes from the transcription response for these exact audio bytes.
# Analysis text, character positions and call duration never manufacture timestamps.
class JrcVoiceQuality::TranscriptionTiming
  class InvalidSource < StandardError; end

  KEY = 'transcription_timing'
  OMISSION_KEY = 'transcription_timing_unavailable'
  MAX_SEGMENTS = 4_000
  MAX_DURATION = 86_400
  FIELDS = %w[schema_version source model call_id text_sha256 audio_sha256 duration_seconds segments].freeze
  SEGMENT_FIELDS = %w[id start end text speaker].freeze

  def self.request_body(model:, tempfile:, filename:, content_type:)
    request_options(model).merge(
      model: model, file: Faraday::UploadIO.new(tempfile.path, content_type.presence || 'audio/mpeg', filename)
    )
  end

  def self.transcription(payload:, model:, call_id:, audio_path:)
    text = payload.is_a?(Hash) && payload['text'].is_a?(String) ? payload['text'].strip : ''
    raise JrcVoiceQuality::TranscriptionError.new('A OpenAI nao retornou texto transcrito.', code: :transcription_failed) if text.blank?

    if call_id
      timing = capture(payload: payload, text: text, model: model, call_id: call_id,
                       audio_sha256: Digest::SHA256.file(audio_path).hexdigest)
    end
    { text: text, timing: timing }
  end

  # Preserve the selected model and request only its documented response
  # format. Models that return text only do not gain inferred timestamps.
  def self.request_options(model)
    case model
    when 'whisper-1'
      { language: 'pt', response_format: 'verbose_json', timestamp_granularities: ['segment'] }
    when 'gpt-4o-transcribe-diarize'
      { language: 'pt', response_format: 'diarized_json', chunking_strategy: 'auto' }
    when 'gpt-transcribe'
      { languages: ['pt'] }
    else
      { language: 'pt' }
    end
  end
  private_class_method :request_options

  def self.capture(payload:, text:, model:, call_id:, audio_sha256:)
    return if payload['segments'].nil? || payload['segments'] == []

    rows = payload['segments']
    raise InvalidSource unless rows.is_a?(Array) && rows.length <= MAX_SEGMENTS

    timing = {
      'schema_version' => 1, 'source' => 'audio_transcription', 'model' => model, 'call_id' => call_id,
      'text_sha256' => Digest::SHA256.hexdigest(text), 'audio_sha256' => audio_sha256,
      'duration_seconds' => payload['duration'],
      'segments' => rows.map { |row| capture_segment(row) }
    }
    validate!(timing, text: text, call_id: call_id)
  end

  def self.capture_segment(row)
    raise InvalidSource unless row.is_a?(Hash) && (row['id'].is_a?(String) || row['id'].is_a?(Integer))

    row.slice('start', 'end', 'text', 'speaker').merge('id' => row.fetch('id').to_s)
  end
  private_class_method :capture_segment

  def self.from_analysis(analysis)
    timing = analysis.fetch('payload_completo').fetch(KEY, nil)
    return if timing.nil?

    validate!(timing, text: analysis['texto_transcrito'], call_id: analysis.fetch('call_id').to_s)
  end

  def self.attach_to_analysis!(analysis:, timing:, call_id:, text:)
    analysis.delete(KEY)
    analysis.delete(OMISSION_KEY)
    analysis['texto_transcrito'] = text
    analysis[KEY] = validate!(timing, text: text, call_id: call_id) if timing
    if timing && !fits_snapshot?(analysis, call_id, text)
      # Optional estimates must not displace a previously readable real timeline.
      JrcVoiceQuality::SegmentSentiment.discard_for_snapshot_limit!(analysis)
    end
    if timing && !fits_snapshot?(analysis, call_id, text)
      analysis.delete(KEY)
      analysis[OMISSION_KEY] = 'snapshot_size_limit'
    end
    return analysis if fits_snapshot?(analysis, call_id, text)

    raise JrcVoiceQuality::AnalysisError.new('A analise excede o limite de leitura da fonte.', code: :analysis_source_too_large)
  end

  def self.validate!(timing, text:, call_id:)
    raise InvalidSource unless valid_header?(timing, text, call_id)

    rows = timing['segments']
    raise InvalidSource unless rows.is_a?(Array) && rows.length.between?(1, MAX_SEGMENTS)
    raise InvalidSource unless rows.all? { |row| valid_segment?(row, timing['duration_seconds']) }
    raise InvalidSource unless valid_sequence?(rows)

    timing
  end

  def self.valid_header?(timing, text, call_id)
    timing.is_a?(Hash) && (timing.keys - FIELDS).empty? && valid_origin?(timing, call_id) && valid_text_binding?(timing, text) &&
      number?(timing['duration_seconds']) && timing['duration_seconds'].positive?
  end
  private_class_method :valid_header?

  def self.valid_origin?(timing, call_id)
    timing['schema_version'] == 1 && timing['source'] == 'audio_transcription' && identifier?(timing['model']) &&
      identifier?(call_id) && timing['call_id'] == call_id && digest?(timing['audio_sha256'])
  end
  private_class_method :valid_origin?

  def self.valid_text_binding?(timing, text)
    text.is_a?(String) && text.valid_encoding? && text.strip.present? && digest?(timing['text_sha256']) &&
      timing['text_sha256'] == Digest::SHA256.hexdigest(text)
  end
  private_class_method :valid_text_binding?

  def self.valid_sequence?(rows)
    rows.pluck('id').uniq.length == rows.length &&
      rows.each_cons(2).all? { |first, last| first['start'] <= last['start'] } &&
      rows.sum { |row| row.fetch('text').bytesize } <= 500_000
  end
  private_class_method :valid_sequence?

  def self.valid_segment?(row, duration)
    return false unless row.is_a?(Hash) && (row.keys - SEGMENT_FIELDS).empty? && identifier?(row['id'])

    valid_segment_time?(row, duration) && valid_segment_text?(row['text']) && valid_speaker?(row['speaker'])
  end
  private_class_method :valid_segment?

  def self.valid_segment_time?(row, duration)
    number?(row['start']) && number?(row['end']) && row['start'] < row['end'] && row['end'] <= duration + 0.01
  end
  private_class_method :valid_segment_time?

  def self.valid_segment_text?(text)
    text.is_a?(String) && text.valid_encoding? && text.strip.present? && text.bytesize <= 16_000
  end
  private_class_method :valid_segment_text?

  def self.valid_speaker?(speaker)
    speaker.nil? || (speaker.is_a?(String) && speaker.valid_encoding? && speaker.length.between?(1, 64))
  end
  private_class_method :valid_speaker?

  def self.number?(value)
    (value.is_a?(Integer) || value.is_a?(Float)) && value.finite? && value.between?(0, MAX_DURATION)
  end
  private_class_method :number?

  def self.identifier?(value)
    value.is_a?(String) && value.match?(/\A[0-9A-Za-z_.:-]{1,255}\z/)
  end
  private_class_method :identifier?

  def self.digest?(value)
    value.is_a?(String) && value.match?(/\A[0-9a-f]{64}\z/)
  end
  private_class_method :digest?

  # The reader repeats summary fields beside payload_completo. Reserve the
  # maximum accepted identifier length and ample space for its creation time;
  # counting only the timing payload could make a previously readable analysis
  # exceed the immutable snapshot's bound. JSON escaping is counted as stored.
  def self.fits_snapshot?(analysis, call_id, text)
    snapshot = JrcContactCenter::QualityAnalysisSnapshot::FIELDS.index_with { |field| analysis[field] }
    snapshot.merge!(
      'id' => 'x' * 255, 'chamada_id' => 'x' * 255, 'created_at' => 'x' * 255,
      'call_id' => call_id, 'status' => analysis['status_monitoria'],
      'nota_final' => analysis.dig('avaliacao_atendente', 'nota_final') || analysis['nota_final'],
      'texto_transcrito' => text, 'payload_completo' => analysis
    )
    JSON.generate(snapshot, max_nesting: 32).bytesize <= JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES
  end
  private_class_method :fits_snapshot?
end
