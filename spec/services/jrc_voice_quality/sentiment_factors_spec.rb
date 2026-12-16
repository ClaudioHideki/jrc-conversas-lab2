# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcVoiceQuality::SentimentFactors do
  let(:text) { 'SYNTHETIC Cliente: o prazo preocupa. Agente: entrega confirmada para sexta.' }
  let(:rows) { [{ 'text' => 'SYNTHETIC Preocupação com o prazo', 'evidence' => 'o prazo preocupa.', 'impact' => 'negativo' }] }
  let(:analysis) { { 'fatores_sentimento' => rows } }

  def attach(source = analysis)
    described_class.attach!(analysis: source, account_id: 42, call_id: 'synthetic-call', text: text)
  end

  def read(source = analysis, **binding)
    values = { analysis: source, account_id: 42, call_id: 'synthetic-call', text: text }.merge(binding)
    described_class.from_analysis(**values)
  end

  it 'leaves legacy sources unchanged and does not infer factors from themes, quality or local heuristics' do
    source = { 'assuntos_abordados' => ['SYNTHETIC service'], 'pontos_positivos' => ['SYNTHETIC praise'], 'nota_final' => 100 }.freeze
    expect(attach(source)).to equal(source)
    expect(read(source)).to eq('schema_version' => 1, 'state' => 'not_reported', 'items' => nil)
    expect(source.keys).to contain_exactly('assuntos_abordados', 'pontos_positivos', 'nota_final')
  end

  it 'distinguishes an explicitly reported empty set from a legacy source without factors' do
    analysis['fatores_sentimento'] = []
    attach
    expect(read).to eq('schema_version' => 1, 'state' => 'reported', 'items' => [])
    expect(read({}).fetch('state')).to eq('not_reported')
  end

  it 'preserves original factors, exposes only supported estimates and keeps transcript quotes private' do
    original = rows.deep_dup
    attach
    result = read
    expect(result).to include('schema_version' => 1, 'state' => 'reported')
    expect(result.fetch('items').sole).to include('text' => rows.sole.fetch('text'), 'impact' => 'negativo')
    expect(result.fetch('items').sole.fetch('id')).to match(/\A[0-9a-f]{64}\z/)
    expect(result.fetch('items').sole.keys).to contain_exactly('id', 'text', 'impact')
    expect(result.to_json).not_to include('o prazo preocupa.', 'evidence', text)
    expect(analysis.fetch('fatores_sentimento')).to eq(original)
    expect(read).to eq(result)
  end

  it 'does not accept unsealed provider rows or create provenance during reading' do
    original = analysis.deep_dup
    expect(read.fetch('state')).to eq('unavailable')
    expect(analysis).to eq(original)
  end

  it 'rejects false, null and malformed factor fields without treating them as an absent source' do
    [false, nil, {}, 'SYNTHETIC scalar', [nil]].each do |value|
      source = { 'fatores_sentimento' => value }
      attach(source)
      expect(read(source)).to eq('schema_version' => 1, 'state' => 'unavailable', 'items' => nil)
      expect(source.fetch(described_class::KEY).fetch('state')).to eq('invalid')
    end
  end

  it 'rejects quotes that are absent from or only approximately match the exact transcript' do
    ['SYNTHETIC foreign call quote', 'O prazo preocupa.'].each do |quote|
      source = { 'fatores_sentimento' => [rows.sole.merge('evidence' => quote)] }
      attach(source)
      expect(read(source).fetch('state')).to eq('unavailable')
    end
  end

  it 'rejects duplicate, oversized, unknown and blank provider rows without dropping invalid entries' do
    invalid = [
      rows * 2, Array.new(11) { |i| rows.sole.merge('text' => "SYNTHETIC factor #{i}") },
      [rows.sole.merge('text' => ' ')], [rows.sole.merge('text' => 'x' * 601)],
      [rows.sole.merge('evidence' => '')], [rows.sole.merge('impact' => 'positive')],
      [rows.sole.merge('extra' => true)], [rows.sole.transform_keys(&:to_sym)]
    ]
    invalid.each do |value|
      source = { 'fatores_sentimento' => value }
      attach(source)
      expect(read(source)).to eq('schema_version' => 1, 'state' => 'unavailable', 'items' => nil)
    end
  end

  it 'rejects generated reserved provenance instead of trusting provider content' do
    analysis[described_class::KEY] = { 'state' => 'reported', 'account_id' => '42' }
    attach
    expect(analysis.fetch(described_class::KEY).fetch('state')).to eq('invalid')
    expect(read.fetch('state')).to eq('unavailable')
  end

  it 'binds estimates to the current account, call and transcript independently of a valid quality score' do
    attach
    expect(read(account_id: 43).fetch('state')).to eq('unavailable')
    expect(read(call_id: 'synthetic-foreign-call').fetch('state')).to eq('unavailable')
    expect(read(text: "#{text} SYNTHETIC changed").fetch('state')).to eq('unavailable')
    expect(read.fetch('state')).to eq('reported')
  end

  it 'rejects changed factors and malformed metadata without exposing a partial valid prefix' do
    attach
    changed = analysis.deep_dup
    changed.fetch('fatores_sentimento').sole['text'] = 'SYNTHETIC changed inference'
    expect(read(changed).fetch('state')).to eq('unavailable')
    [nil, false, {}, analysis.fetch(described_class::KEY).merge('unexpected' => true)].each do |value|
      expect(read(analysis.merge(described_class::KEY => value)).fetch('state')).to eq('unavailable')
    end
  end

  it 'preserves factors and stable identifiers across native JSON persistence and object-key ordering' do
    attach
    restored = JSON.parse(analysis.to_json).transform_values do |value|
      value.is_a?(Hash) ? value.to_a.reverse.to_h : value
    end
    restored['fatores_sentimento'] = restored.fetch('fatores_sentimento').map { |row| row.to_a.reverse.to_h }
    expect(read(restored)).to eq(read)
  end

  it 'requires native bindings when factors are supplied and never rewrites the historical source on read' do
    [nil, false, '', 0].each do |value|
      source = analysis.deep_dup
      described_class.attach!(analysis: source, account_id: value, call_id: 'synthetic-call', text: text)
      original = source.deep_dup
      expect(read(source).fetch('state')).to eq('unavailable')
      expect(source).to eq(original)
    end
  end
end
