# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdPublicationProbe do
  let(:plan) do
    { 'resource' => 'audio', 'external_id' => '6', 'kind' => 'moh', 'links' => [],
      'source' => { 'name' => 'Old' }, 'fields' => { 'alias' => 'New' } }
  end

  def probe(name, category)
    service = described_class.new(double, double, plan)
    row = { 'type' => 'moh', 'categoria_id' => category }
    allow(service).to receive(:validated_pairs).and_return([[{ id: '6', name: name }], [row]])
    service
  end

  it 'retains the music category on a rename and requires a matching readback' do
    probe('Old', '71').before
    expect(JSON.parse(Pabx::BrdCommand.new(plan).encode({}))).to eq('alias' => 'New', 'categoria_id' => 71)
    expect(probe('New', 70).after('6')).to be_nil
    expect(probe('New', 71).after('6')).to include(kind: 'moh')
  end

  it 'blocks an ambiguous category before sending' do
    expect { probe('Old', '71x').before }.to raise_error(JrcContactCenter::OperationError)
  end
end
