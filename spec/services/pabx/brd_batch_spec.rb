# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdBatch do
  let(:mapping) { instance_double(Pabx::ScopeMapping) }
  let(:client) { instance_double(Pabx::Client) }
  let(:batch) { described_class.new({ 'inicial' => '099', 'qtde' => 2 }, mapping) }
  let(:rows) { [] }

  before do
    allow(mapping).to receive(:matches?) { |value| value == 8 }
    allow(mapping).to receive(:extension_number) { |value| value.delete_prefix('8') }
    allow(client).to receive(:request).with(:get, '/api/v1/admin/ramais').and_return('ramais' => rows)
  end

  it 'preserves leading zeros and blocks an occupied number before a silent partial creation' do
    expect(batch.before(client)).to eq(snapshot: %w[099 100])
    rows << { 'id' => 4, 'accountcode' => 8, 'name' => '8099', 'alias' => '099' }
    expect { batch.before(client) }.to raise_error(JrcContactCenter::OperationError)
    expect(batch.after(client)).to eq('uncertain')
    rows << { 'id' => 5, 'accountcode' => 8, 'name' => '8100', 'alias' => '100' }
    expect(batch.after(client)).to eq('accepted')
    rows << rows.last.merge('id' => 6)
    expect(batch.after(client)).to eq('uncertain')
  end

  it 'requires the full technical identity even with a matching alias' do
    rows << { 'id' => 1, 'accountcode' => 8, 'name' => '9111', 'alias' => '111' }
    expect { batch.before(client) }.to raise_error(Pabx::Error)
  end
end
