# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdCredentialRotation do
  let(:service) do
    described_class.new(account: double, user_id: 51, unit: double, source: { origin: 'test', scope: {} }, domain: 'test.invalid')
  end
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
