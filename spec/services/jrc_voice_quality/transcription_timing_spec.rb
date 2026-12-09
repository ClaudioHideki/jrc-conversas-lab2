require 'rails_helper'

RSpec.describe JrcVoiceQuality::TranscriptionTiming do
  let(:text) { 'Bom dia. Como posso ajudar?' }
  let(:call_id) { 'synthetic-call-1' }
  let(:audio_sha256) { Digest::SHA256.hexdigest('synthetic audio bytes') }
  let(:payload) do
    {
      'duration' => 4.0,
      'text' => text,
      'segments' => [
        { 'id' => 0, 'start' => 0.0, 'end' => 1.25, 'text' => 'Bom dia.', 'tokens' => [1, 2] },
        { 'id' => 1, 'start' => 1.25, 'end' => 3.5, 'text' => 'Como posso ajudar?' }
      ]
    }
  end
  let(:timing) do
    described_class.capture(payload: payload, text: text, model: 'whisper-1', call_id: call_id, audio_sha256: audio_sha256)
  end
  let(:analysis) { { 'texto_transcrito' => text, 'resumo_conversa' => 'Conversa sintética.' } }
  let(:snapshot_data) do
    {
      'id' => 'synthetic-analysis-1', 'chamada_id' => 'synthetic-native-call-1', 'call_id' => call_id,
      'texto_transcrito' => text, 'payload_completo' => analysis
    }
  end

  it 'preserves supplied segment times and binds them to the original text, audio bytes and call' do
    expect(timing).to include(
      'schema_version' => 1, 'source' => 'audio_transcription', 'model' => 'whisper-1', 'call_id' => call_id,
      'text_sha256' => Digest::SHA256.hexdigest(text), 'audio_sha256' => audio_sha256, 'duration_seconds' => 4.0
    )
    segments = [
      { 'id' => '0', 'start' => 0.0, 'end' => 1.25, 'text' => 'Bom dia.' },
      { 'id' => '1', 'start' => 1.25, 'end' => 3.5, 'text' => 'Como posso ajudar?' }
    ]
    expect(timing.fetch('segments')).to eq(segments)
    expect(payload.fetch('segments').first).to include('id' => 0, 'tokens' => [1, 2])
  end

  it 'accepts documented diarized text with speaker prefixes without changing the original text or segment speech' do
    source_text = "Agent: Bom dia.\n A: Preciso de ajuda."
    source = {
      'duration' => 5.0, 'text' => source_text,
      'segments' => [
        { 'type' => 'transcript.text.segment', 'id' => 'seg_001', 'start' => 0.0, 'end' => 1.4,
          'text' => 'Bom dia.', 'speaker' => 'agent' },
        { 'type' => 'transcript.text.segment', 'id' => 'seg_002', 'start' => 1.4, 'end' => 4.8,
          'text' => 'Preciso de ajuda.', 'speaker' => 'A' }
      ]
    }

    result = described_class.capture(payload: source, text: source_text, model: 'gpt-4o-transcribe-diarize',
                                     call_id: call_id, audio_sha256: audio_sha256)

    expect(result.fetch('text_sha256')).to eq(Digest::SHA256.hexdigest(source_text))
    expect(result.fetch('segments').pluck('speaker')).to eq(%w[agent A])
    expect(result.fetch('segments').pluck('text')).to eq(['Bom dia.', 'Preciso de ajuda.'])
    expect(source.fetch('text')).to eq(source_text)
  end

  it 'does not manufacture a timeline when the source has no segments' do
    [payload.except('segments'), payload.merge('segments' => [])].each do |source|
      expect(described_class.capture(payload: source, text: text, model: 'gpt-4o-mini-transcribe',
                                     call_id: call_id, audio_sha256: audio_sha256)).to be_nil
    end
  end

  {
    'a scalar segment collection' => { 'duration' => 4, 'segments' => '0: Bom dia.' },
    'a non-object segment' => { 'duration' => 4, 'segments' => [nil] },
    'a negative start time' => { 'duration' => 4, 'segments' => [{ 'id' => 0, 'start' => -1, 'end' => 2, 'text' => 'Bom dia.' }] },
    'an end before the start' => { 'duration' => 4, 'segments' => [{ 'id' => 0, 'start' => 2, 'end' => 1, 'text' => 'Bom dia.' }] },
    'an end outside the source duration' => { 'duration' => 4, 'segments' => [{ 'id' => 0, 'start' => 0, 'end' => 5, 'text' => 'Bom dia.' }] },
    'a string duration' => { 'duration' => '4', 'segments' => [{ 'id' => 0, 'start' => 0, 'end' => 2, 'text' => 'Bom dia.' }] },
    'duplicate segment identities' => { 'duration' => 4, 'segments' => [
      { 'id' => 0, 'start' => 0, 'end' => 1, 'text' => 'Bom dia.' },
      { 'id' => 0, 'start' => 1, 'end' => 2, 'text' => 'Como posso ajudar?' }
    ] },
    'out-of-order start times' => { 'duration' => 4, 'segments' => [
      { 'id' => 0, 'start' => 2, 'end' => 3, 'text' => 'Bom dia.' },
      { 'id' => 1, 'start' => 0, 'end' => 1, 'text' => 'Como posso ajudar?' }
    ] }
  }.each do |description, source|
    it "rejects #{description}" do
      expect do
        described_class.capture(payload: source, text: text, model: 'whisper-1', call_id: call_id, audio_sha256: audio_sha256)
      end.to raise_error(described_class::InvalidSource)
    end
  end

  it 'rejects an oversized segment collection and oversized segment text' do
    source = payload.merge('segments' => Array.new(described_class::MAX_SEGMENTS + 1) { payload.fetch('segments').first.dup })
    expect do
      described_class.capture(payload: source, text: text, model: 'whisper-1', call_id: call_id, audio_sha256: audio_sha256)
    end.to raise_error(described_class::InvalidSource)

    source = payload.deep_dup
    source.fetch('segments').first['text'] = 'a' * 16_001
    expect do
      described_class.capture(payload: source, text: text, model: 'whisper-1', call_id: call_id, audio_sha256: audio_sha256)
    end.to raise_error(described_class::InvalidSource)
  end

  it 'reads a bound immutable snapshot without changing its source data' do
    analysis[described_class::KEY] = timing
    snapshot = JrcContactCenter::QualityAnalysisSnapshot.new(analysis: snapshot_data, authorized_call_id: call_id)

    expect(described_class.from_analysis(snapshot.data)).to eq(timing)
    expect(snapshot.data.fetch('payload_completo').fetch(described_class::KEY)).to be_frozen
    expect(analysis.fetch(described_class::KEY)).to eq(timing)
  end

  it 'rejects timing copied to another call or paired with a changed transcript' do
    analysis[described_class::KEY] = timing

    expect { described_class.from_analysis(snapshot_data.merge('call_id' => 'synthetic-other-call')) }
      .to raise_error(described_class::InvalidSource)
    expect { described_class.from_analysis(snapshot_data.merge('texto_transcrito' => 'Texto substituído.')) }
      .to raise_error(described_class::InvalidSource)
  end

  it 'rejects malformed audio digests and unrecognized persisted timing fields' do
    analysis[described_class::KEY] = timing.merge('audio_sha256' => 'not-a-digest')
    expect { described_class.from_analysis(snapshot_data) }.to raise_error(described_class::InvalidSource)

    analysis[described_class::KEY] = timing.merge('sentiment' => 'invented')
    expect { described_class.from_analysis(snapshot_data) }.to raise_error(described_class::InvalidSource)
  end

  it 'keeps historical analyses without a timing payload readable' do
    expect(described_class.from_analysis(snapshot_data)).to be_nil
    expect(analysis).not_to have_key(described_class::KEY)
  end

  it 'removes timing and omission claims generated by the analysis model when no timed source exists' do
    analysis['texto_transcrito'] = 'Texto alterado pelo modelo.'
    analysis[described_class::KEY] = { 'segments' => ['fabricated'] }
    analysis[described_class::OMISSION_KEY] = 'snapshot_size_limit'

    described_class.attach_to_analysis!(analysis: analysis, timing: nil, call_id: call_id, text: text)

    expect(analysis).to include('texto_transcrito' => text, 'resumo_conversa' => 'Conversa sintética.')
    expect(analysis).not_to have_key(described_class::KEY)
    expect(analysis).not_to have_key(described_class::OMISSION_KEY)
  end

  it 'replaces an analysis-model timeline only with validated transcription timing' do
    analysis[described_class::KEY] = { 'segments' => ['fabricated'] }
    analysis[described_class::OMISSION_KEY] = 'fabricated'

    described_class.attach_to_analysis!(analysis: analysis, timing: timing, call_id: call_id, text: text)

    expect(analysis.fetch(described_class::KEY)).to eq(timing)
    expect(analysis).not_to have_key(described_class::OMISSION_KEY)
    expect(described_class.from_analysis(snapshot_data)).to eq(timing)
  end

  it 'omits a whole oversized timeline with an explicit reason while preserving a readable untruncated analysis' do
    rows = Array.new(22) do |index|
      { 'id' => index, 'start' => index * 10, 'end' => (index * 10) + 9, 'text' => 'a' * 16_000, 'speaker' => 'A' * 64 }
    end
    source_text = rows.pluck('text').join(' ')
    source_timing = described_class.capture(payload: { 'duration' => 220, 'segments' => rows }, text: source_text,
                                            model: 'gpt-4o-transcribe-diarize', call_id: call_id, audio_sha256: audio_sha256)
    source_analysis = { 'texto_transcrito' => source_text, 'resumo_conversa' => 'Conversa sintética longa.' }
    reader_data = snapshot_data.merge('texto_transcrito' => source_text, 'payload_completo' => source_analysis)
    source_analysis[described_class::KEY] = source_timing
    expect(JSON.generate(reader_data).bytesize).to be > JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES

    described_class.attach_to_analysis!(analysis: source_analysis, timing: source_timing, call_id: call_id, text: source_text)

    expect(source_analysis).not_to have_key(described_class::KEY)
    expect(source_analysis.fetch(described_class::OMISSION_KEY)).to eq('snapshot_size_limit')
    expect(source_analysis.fetch('texto_transcrito')).to eq(source_text)
    expect(source_timing.fetch('segments').pluck('text')).to eq(rows.pluck('text'))
    expect(JSON.generate(reader_data).bytesize).to be <= JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES
    expect { JrcContactCenter::QualityAnalysisSnapshot.new(analysis: reader_data, authorized_call_id: call_id) }.not_to raise_error
  end

  it 'rejects an analysis that remains too large without timing instead of persisting an unreadable source' do
    oversized_text = 'a' * JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES

    expect do
      described_class.attach_to_analysis!(analysis: analysis, timing: nil, call_id: call_id, text: oversized_text)
    end.to raise_error(JrcVoiceQuality::AnalysisError) { |error| expect(error.code).to eq(:analysis_source_too_large) }
  end

  it 'preserves real timestamps when optional segment estimates alone would exceed the immutable snapshot budget' do
    analysis[described_class::KEY] = timing
    analysis[JrcVoiceQuality::SegmentSentiment::OMISSION_KEY] = 'snapshot_size_limit'
    reserved = JrcContactCenter::QualityAnalysisSnapshot::FIELDS.index_with { |field| analysis[field] }
    reserved.merge!('id' => 'x' * 255, 'chamada_id' => 'x' * 255, 'created_at' => 'x' * 255,
                    'call_id' => call_id, 'payload_completo' => analysis)
    available = (JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES - JSON.generate(reserved).bytesize - 10) / 2
    analysis['resumo_conversa'] += 'a' * available
    reserved['resumo_conversa'] = analysis['resumo_conversa']
    analysis.delete(JrcVoiceQuality::SegmentSentiment::OMISSION_KEY)
    analysis[JrcVoiceQuality::SegmentSentiment::PROVIDER_KEY] = timing.fetch('segments').map do |row|
      { 'segment_id' => row.fetch('id'), 'sentimento' => 'neutro', 'confianca' => 'baixa' }
    end
    JrcVoiceQuality::SegmentSentiment.attach!(analysis: analysis, timing: timing, call_id: call_id, text: text)
    expect(JSON.generate(reserved).bytesize).to be > JrcContactCenter::QualityAnalysisSnapshot::MAX_BYTES

    described_class.attach_to_analysis!(analysis: analysis, timing: timing, call_id: call_id, text: text)

    expect(analysis.fetch(described_class::KEY)).to eq(timing)
    expect(analysis).not_to have_key(JrcVoiceQuality::SegmentSentiment::KEY)
    expect(analysis.fetch(JrcVoiceQuality::SegmentSentiment::OMISSION_KEY)).to eq('snapshot_size_limit')
    expect { JrcContactCenter::QualityAnalysisSnapshot.new(analysis: snapshot_data, authorized_call_id: call_id) }.not_to raise_error
  end
end
