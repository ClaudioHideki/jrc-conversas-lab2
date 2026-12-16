# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('spec/integration/jrc_contact_center/owned_quality_source')
require Rails.root.join('spec/integration/jrc_contact_center/owned_quality_evidence')

RSpec.describe SyntheticRecordedCallQuality do
  it 'keeps legacy source models unknown and binds only the existing history fixture to its explicit synthetic response model' do
    legacy = TelephonyCallRecord.new(id: 1, external_unique_id: 'synthetic-recording-owned-allowed')
    history = TelephonyCallRecord.new(id: 2, external_unique_id: 'synthetic-recording-owned-extra-01')
    old_source = described_class.source(legacy)
    new_source = described_class.source(history)

    expect(JrcVoiceQuality::AnalysisProvenance.from_analysis(old_source.fetch('payload_completo'))).to be_nil
    expect(JrcVoiceQuality::AnalysisProvenance.from_analysis(new_source.fetch('payload_completo'))).to eq('synthetic-provider-response-model')
    expect(old_source.fetch('texto_transcrito')).to eq(new_source.fetch('texto_transcrito'))
    expect(old_source.fetch('created_at')).to eq(new_source.fetch('created_at'))
  end

  it 'binds only the separate timed fixture to the exact existing audio bytes while preserving the original untimed source' do
    timed = TelephonyCallRecord.new(id: 3, external_unique_id: 'synthetic-recording-owned-extra-20')
    legacy = TelephonyCallRecord.new(id: 1, external_unique_id: 'synthetic-recording-owned-allowed')
    source = described_class.source(timed)
    timing = JrcVoiceQuality::TranscriptionTiming.from_analysis(source)

    expect(timing.fetch('call_id')).to eq(timed.external_unique_id)
    expect(timing.fetch('audio_sha256')).to eq(Digest::SHA256.hexdigest(SyntheticRecordedCallMedia.for_record(timed)))
    expect(timing.fetch('segments').pluck('start')).to eq([0, 85])
    expect(timing.fetch('duration_seconds')).to eq(90)
    estimates = JrcVoiceQuality::SegmentSentiment.presentation(analysis: source, timing: timing)
    expected = [{ 'segment_id' => '0', 'sentiment' => 'negativo', 'confidence' => 'media' },
                { 'segment_id' => '1', 'sentiment' => 'critico', 'confidence' => 'baixa' }]
    expect(estimates.fetch(:segment_sentiments)).to eq(expected)
    expect(source.fetch('sentimento_cliente')).to eq('positivo')
    expect(JrcVoiceQuality::TranscriptionTiming.from_analysis(described_class.source(legacy))).to be_nil
  end

  it 'refuses installation outside the owned native recording server without modifying the provider client' do
    before = JrcVoiceQuality::SupabaseClient.ancestors
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect { described_class.install! }.to raise_error(RuntimeError, /Owned recording media boundary/)
    end
    expect(JrcVoiceQuality::SupabaseClient.ancestors).to eq(before)
  end

  it 'refuses an analysis before reading any account or inventing a provider value outside the owned environment' do
    expect(Account).not_to receive(:find)
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect { described_class.analysis(1, 'not-owned') }.to raise_error(RuntimeError, /Owned recording media boundary/)
      expect { SyntheticRecordedCallQualityReadState.change(1, 1, 'absent') }
        .to raise_error(RuntimeError, /Owned recording media boundary/)
      expect { SyntheticRecordedCallQualityReadState.change(1, 1, 'unavailable') }
        .to raise_error(RuntimeError, /Owned recording media boundary/)
      %w[processando erro concluido].each do |mode|
        expect { SyntheticRecordedCallQualityReadState.change(1, 1, mode) }.to raise_error(RuntimeError, /Owned recording media boundary/)
      end
      expect { SyntheticRecordedCallQualityReadState.change(1, 1, 'unknown') }.to raise_error(ArgumentError)
    end
  end

  it 'refuses SQL evidence outside the same exact owned environment without creating a correction' do
    expect(JrcContactCenter::QualityReviewRevision).not_to receive(:create!)
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect { JrcContactCenter::SyntheticQualityReviewEvidence.read(1, 1) }.to raise_error(RuntimeError, /Owned recording media boundary/)
    end
  end

  it 'requires an unchanged original and a contiguous native revision sequence rather than trusting positive counters' do
    original = { 'resumo_conversa' => 'SYNTHETIC original', 'payload_completo' => {}, 'id' => 'synthetic',
                 'call_id' => 'call', 'chamada_id' => 'source' }
    snapshot = JrcContactCenter::QualityAnalysisSnapshot.new(analysis: original, authorized_call_id: 'call')
    row = instance_double(
      JrcContactCenter::QualityReviewRevision,
      revision: 2, original_analysis: JrcContactCenter::QualityReviewPresentation.original(snapshot), source_sha256: snapshot.sha256
    )
    expect { JrcContactCenter::SyntheticQualityReviewEvidence.require_original!([row], snapshot) }.to raise_error(RuntimeError, /revision sequence/)
  end

  it 'refuses the new aggregate provider boundary outside the same owned environment before reading native accounts' do
    expect(Account).not_to receive(:find)
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect do
        described_class.metrics(account_id: 1, call_ids: ['SYNTHETIC-not-owned'], observed_before: Time.current)
      end.to raise_error(RuntimeError, /Owned recording media boundary/)
    end
  end

  it 'preserves the metric reader class when installation is refused outside the alternate owned server' do
    before = JrcVoiceQuality::AnalysisMetricReader.ancestors
    processing_before = JrcVoiceQuality::CallProcessingReader.ancestors
    with_modified_env(GITHUB_ACTIONS: 'false') do
      expect { described_class.install! }.to raise_error(RuntimeError, /Owned recording media boundary/)
    end
    expect(JrcVoiceQuality::AnalysisMetricReader.ancestors).to eq(before)
    expect(JrcVoiceQuality::CallProcessingReader.ancestors).to eq(processing_before)
  end

  it 'retains the legacy fixture byte content unless an explicit owned factor state was selected' do
    record = TelephonyCallRecord.new(id: 1, external_unique_id: 'synthetic-recording-owned-allowed')
    account = Account.new(id: 42)
    legacy = described_class.source(record)
    original = legacy.deep_dup
    expect(described_class.factor_source(legacy, account, record, 'available')).to eq(original)
    expect(legacy.fetch('payload_completo')).not_to have_key('fatores_sentimento')
    expect(legacy).to eq(original)
  end

  it 'supplies explicit supported, empty and invalid upstream states without creating a review or changing the original text' do
    record = TelephonyCallRecord.new(id: 1, external_unique_id: 'synthetic-recording-owned-allowed')
    account = Account.new(id: 42)
    states = { 'factors_reported' => 'reported', 'factors_empty' => 'reported', 'factors_invalid' => 'unavailable' }
    states.each do |mode, state|
      source = described_class.factor_source(described_class.source(record), account, record, mode)
      factors = JrcVoiceQuality::SentimentFactors.from_analysis(
        analysis: source.fetch('payload_completo'), account_id: account.id, call_id: record.external_unique_id, text: source.fetch('texto_transcrito')
      )
      expect(factors.fetch('state')).to eq(state)
      expect(source.fetch('texto_transcrito')).to eq('SYNTHETIC original transcript never changed')
    end
    expect(JrcContactCenter::QualityReviewRevision.count).to eq(0)
  end

  it 'does not permit the new factor controls outside the exact owned recording environment' do
    expect(Account).not_to receive(:find)
    with_modified_env(GITHUB_ACTIONS: 'false') do
      %w[factors_reported factors_empty factors_invalid].each do |mode|
        expect { SyntheticRecordedCallQualityReadState.change(1, 1, mode) }
          .to raise_error(RuntimeError, /Owned recording media boundary/)
      end
    end
  end
end
