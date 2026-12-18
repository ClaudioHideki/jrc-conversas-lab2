require 'rails_helper'

RSpec.describe JrcVoiceQuality::SegmentSentiment do
  let(:text) { 'SYNTHETIC first. SYNTHETIC second.' }
  let(:call_id) { 'synthetic-segment-call' }
  let(:timing) do
    JrcVoiceQuality::TranscriptionTiming.capture(
      payload: { 'duration' => 90, 'segments' => [
        { 'id' => 0, 'start' => 0, 'end' => 40, 'text' => 'SYNTHETIC first.' },
        { 'id' => 1, 'start' => 85, 'end' => 89.9, 'text' => 'SYNTHETIC second.' }
      ] }, text: text, model: 'whisper-1', call_id: call_id, audio_sha256: Digest::SHA256.hexdigest('SYNTHETIC same audio')
    )
  end
  let(:rows) do
    [{ 'segment_id' => '0', 'sentimento' => 'negativo', 'confianca' => 'media' },
     { 'segment_id' => '1', 'sentimento' => 'critico', 'confianca' => 'baixa' }]
  end
  let(:analysis) do
    value = { 'texto_transcrito' => text, 'sentimento_cliente' => 'positivo', described_class::PROVIDER_KEY => rows }
    JrcVoiceQuality::AnalysisProvenance.attach!(analysis: value, response: { 'model' => 'synthetic-actual-response-model' })
  end
  let(:snapshot) do
    { 'call_id' => call_id, 'texto_transcrito' => text,
      'payload_completo' => analysis.merge(JrcVoiceQuality::TranscriptionTiming::KEY => timing) }
  end

  def attach(value = analysis, source = timing)
    described_class.attach!(analysis: value, timing: source, call_id: call_id, text: text)
  end

  it 'binds every estimate to the exact call, text, original audio and real timeline without changing aggregate sentiment' do
    original = timing.deep_dup
    attach
    result = described_class.presentation(analysis: snapshot, timing: timing)
    expect(result).to include(segment_sentiment_status: 'provided')
    expected = [{ 'segment_id' => '0', 'sentiment' => 'negativo', 'confidence' => 'media' },
                { 'segment_id' => '1', 'sentiment' => 'critico', 'confidence' => 'baixa' }]
    expect(result.fetch(:segment_sentiments)).to eq(expected)
    expect(analysis.fetch('sentimento_cliente')).to eq('positivo')
    expect(analysis.fetch(described_class::KEY)).to include('call_id' => call_id, 'audio_sha256' => timing['audio_sha256'])
    expect(timing).to eq(original)
    expect(analysis).not_to have_key(described_class::PROVIDER_KEY)
  end

  it 'uses native source order rather than an invented order from the generated response' do
    analysis[described_class::PROVIDER_KEY] = rows.reverse
    attach
    expect(analysis.fetch(described_class::KEY).fetch('estimates').pluck('segment_id')).to eq(%w[0 1])
  end

  it 'preserves the legacy DTO when neither estimates nor an omission was supplied' do
    analysis.delete(described_class::PROVIDER_KEY)
    expect(described_class.presentation(analysis: snapshot, timing: timing)).to eq({})
  end

  it 'removes generated provenance and does not invent timed estimates for an untimed transcription' do
    analysis[described_class::KEY] = { 'model' => 'SYNTHETIC forged model' }
    analysis[described_class::OMISSION_KEY] = 'SYNTHETIC forged omission'
    attach(analysis, nil)
    expect(analysis).not_to have_key(described_class::KEY)
    expect(analysis).not_to have_key(described_class::OMISSION_KEY)
    expect(analysis).not_to have_key(described_class::PROVIDER_KEY)
  end

  it 'does not substitute configuration or generated model names when the response did not identify the model' do
    analysis.delete(JrcVoiceQuality::AnalysisProvenance::KEY)
    analysis[described_class::KEY] = { 'model' => 'SYNTHETIC forged model' }
    attach
    expect(analysis.fetch(described_class::KEY).fetch('model')).to be_nil
    expect(described_class.presentation(analysis: snapshot, timing: timing).fetch(:segment_sentiment_source).fetch('model')).to be_nil
  end

  {
    'missing estimates' => nil,
    'false instead of estimates' => false,
    'a scalar collection' => 'negative',
    'missing source segments' => [],
    'an unknown segment' => [{ 'segment_id' => 'foreign', 'sentimento' => 'negativo', 'confianca' => 'media' },
                             { 'segment_id' => '1', 'sentimento' => 'neutro', 'confianca' => 'baixa' }],
    'duplicate segments' => [{ 'segment_id' => '0', 'sentimento' => 'negativo', 'confianca' => 'media' }] * 2
  }.each do |label, value|
    it "keeps valid aggregate and timing data but explicitly marks #{label} unavailable" do
      analysis[described_class::PROVIDER_KEY] = value
      attach
      expect(analysis).not_to have_key(described_class::KEY)
      expect(analysis.fetch('sentimento_cliente')).to eq('positivo')
      result = described_class.presentation(analysis: snapshot, timing: timing)
      expect(result.fetch(:segment_sentiments)).to eq([])
      expect(result.fetch(:segment_sentiment_status)).to eq(value.nil? ? 'not_returned_by_analysis' : 'invalid_provider_result')
    end
  end

  it 'rejects generated timestamps, classifications outside the native domain and numeric confidence instead of silently normalizing them' do
    [{ 'start' => 20 }, { 'sentimento' => 'SYNTHETIC unknown class' }, { 'confianca' => 0.99 }].each do |change|
      value = analysis.deep_dup
      value[described_class::PROVIDER_KEY].first.merge!(change)
      attach(value)
      expect(value).not_to have_key(described_class::KEY)
      expect(value.fetch(described_class::OMISSION_KEY)).to eq('invalid_provider_result')
    end
  end

  it 'revalidates stored source fingerprints, calls, model provenance and per-segment domains on each read' do
    attach
    [['call_id', 'another-call'], ['audio_sha256', 'a' * 64], ['text_sha256', 'b' * 64],
     ['timing_sha256', 'c' * 64], ['origin', 'SYNTHETIC inferred time'], ['model', 'SYNTHETIC configured model']].each do |field, value|
      source = snapshot.deep_dup
      source.fetch('payload_completo').fetch(described_class::KEY)[field] = value
      expect { described_class.presentation(analysis: source, timing: timing) }.to raise_error(described_class::InvalidSource)
    end
    source = snapshot.deep_dup
    source.fetch('payload_completo').fetch(described_class::KEY).fetch('estimates').first['confidence'] = false
    expect { described_class.presentation(analysis: source, timing: timing) }.to raise_error(described_class::InvalidSource)
  end

  it 'accepts the same persisted JSON with reordered object keys without rewriting the original source' do
    attach
    reordered = JSON.parse(JSON.generate(timing))
    reordered.fetch('segments').each { |row| row.replace(row.to_a.reverse.to_h) }
    reordered = reordered.to_a.reverse.to_h
    expect(described_class.presentation(analysis: snapshot, timing: reordered).fetch(:segment_sentiment_status)).to eq('provided')
  end

  it 'reports explicit snapshot omission while preserving the existing immutable timing and aggregate source' do
    attach
    described_class.discard_for_snapshot_limit!(analysis)
    expect(analysis).not_to have_key(described_class::KEY)
    expect(described_class.presentation(analysis: snapshot, timing: timing)).to eq(
      segment_sentiments: [], segment_sentiment_status: 'snapshot_size_limit'
    )
  end

  it 'rejects ambiguous or unknown stored omission states rather than presenting a fictitious successful analysis' do
    attach
    analysis[described_class::OMISSION_KEY] = 'snapshot_size_limit'
    expect { described_class.presentation(analysis: snapshot, timing: timing) }.to raise_error(described_class::InvalidSource)
    analysis.delete(described_class::KEY)
    analysis[described_class::OMISSION_KEY] = 'SYNTHETIC unknown reason'
    expect { described_class.presentation(analysis: snapshot, timing: timing) }.to raise_error(described_class::InvalidSource)
  end
end
