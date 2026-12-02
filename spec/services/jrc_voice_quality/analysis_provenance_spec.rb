# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcVoiceQuality::AnalysisProvenance do
  let(:analysis) { { 'resumo_conversa' => 'SYNTHETIC original summary', 'texto_transcrito' => 'SYNTHETIC transcript' } }
  let(:reported) { { 'model' => 'synthetic-org/response-model:1', 'id' => 'not-a-model', 'usage' => { 'total_tokens' => 42 } } }

  it 'keeps only the model reported outside the analysis content and preserves the original analysis values' do
    original = analysis.deep_dup
    described_class.attach!(analysis: analysis, response: reported)

    expect(analysis).to include(original)
    expect(analysis.fetch(described_class::KEY)).to eq(
      'schema_version' => 1, 'origin' => 'provider_response', 'model' => 'synthetic-org/response-model:1'
    )
    expect(described_class.from_analysis(analysis)).to eq('synthetic-org/response-model:1')
    expect(analysis.to_json).not_to include('total_tokens', 'not-a-model')
  end

  it 'does not infer provenance from a legacy analysis model field' do
    analysis['model'] = 'synthetic-unverified-model'

    expect(described_class.from_analysis(analysis)).to be_nil
  end

  it 'removes content-supplied provenance when the response does not report a model' do
    analysis[described_class::KEY] = { 'schema_version' => 1, 'origin' => 'provider_response', 'model' => 'synthetic-forged' }
    described_class.attach!(analysis: analysis, response: {})

    expect(analysis).not_to have_key(described_class::KEY)
    expect(described_class.from_analysis(analysis)).to be_nil
  end

  [nil, '', { 'name' => 'synthetic-object' }, "synthetic\nmodel", 'x' * 256, 'https://synthetic.internal/model'].each_with_index do |invalid, index|
    it "leaves an invalid response model unavailable in case #{index}" do
      described_class.attach!(analysis: analysis, response: { 'model' => invalid })

      expect(analysis).not_to have_key(described_class::KEY)
      expect(analysis.fetch('resumo_conversa')).to eq('SYNTHETIC original summary')
    end
  end

  [
    { 'schema_version' => 2, 'origin' => 'provider_response', 'model' => 'synthetic-model' },
    { 'schema_version' => 1, 'origin' => 'configured_model', 'model' => 'synthetic-model' },
    { 'schema_version' => 1, 'origin' => 'provider_response', 'model' => ['synthetic-model'] },
    { 'schema_version' => 1, 'origin' => 'provider_response', 'model' => 'synthetic-model', 'credential' => 'SYNTHETIC private' }
  ].each_with_index do |invalid, index|
    it "does not present unsupported or malformed source metadata #{index}" do
      analysis[described_class::KEY] = invalid

      expect(described_class.from_analysis(analysis)).to be_nil
    end
  end
end
