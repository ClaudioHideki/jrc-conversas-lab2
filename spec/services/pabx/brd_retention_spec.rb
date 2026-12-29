# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::PabxPublicationOptions do
  it 'keeps an imported shift distinct from the routing calendar with the same id' do
    rule = { 'times' => [{ 'id' => 23, 'name' => 'Calendar' }] }
    options = described_class.new(context: { account: double }, unit: double, origin: 'test', scope: {}, rule: rule, access: double)
    entry = double(id: 23, external_id: '7', content: '{"name":"Shift"}', attributes: {})
    allow(options).to receive(:entries).with('hours').and_return(double(find: entry))

    expect(options.option('hours', 23)).to include('external_id' => '7', 'name' => 'Shift')
    expect(options.option('hours', 23, routing: true)).to include('external_id' => '23', 'routing_catalog' => 'times')
    expect { options.option('hours', 24, routing: true) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end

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

RSpec.describe JrcContactCenter::BrdCredentialRotation do
  let(:service) { described_class.new(account: double, user_id: 51, unit: double, origin: 'test', scope: {}, domain: 'test.invalid') }
  let(:mapping) { instance_double(Pabx::ScopeMapping) }
  let(:credential) { double }
  let(:row) { { 'name' => '81001', 'accountcode' => 8 } }
  let(:rows) { [row] }

  before do
    catalog = instance_double(Pabx::BrdCatalog)
    allow(Pabx::BrdCatalog).to receive(:new).with(mapping).and_return(catalog)
    allow(catalog).to receive(:validated_pairs).and_return([[{ id: '61', name: '1001' }], rows])
    allow(mapping).to receive(:matches?).with(8).and_return(true)
    allow(mapping).to receive(:extension_number).with('81001').and_return('1001')
    allow(service).to receive(:binding_for).with(false).and_return([61, 51])
    service.instance_variable_set(:@credential, credential)
  end

  it 'does not use a second local device or another tenant' do
    rows << row.dup
    expect { service.bind!(double, mapping, '61') }.to raise_error(Pundit::NotAuthorizedError)
    rows.pop
    allow(mapping).to receive(:matches?).with(8).and_return(false)
    expect { service.bind!(double, mapping, '61') }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'checks the same binding with a lock and never writes a malformed reply' do
    service.bind!(double, mapping, '61')
    expect { service.apply!('nova_senha' => 'short') }.to raise_error(Pabx::Error)
    allow(service).to receive(:binding_for).with(true).and_return([61, 52], [61, 51])
    value = SecureRandom.hex(16)
    expect { service.apply!('nova_senha' => value) }.to raise_error(Pundit::NotAuthorizedError)
    expect(credential).to receive(:update!).with(password: value).once
    service.apply!('nova_senha' => value)
  end
end
