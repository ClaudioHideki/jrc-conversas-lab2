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

RSpec.describe JrcContactCenter::BrdRemovalGuard do
  let(:account) { double }
  let(:guard) { described_class.new(account, 'origin') }
  let(:entries) { double }
  let(:item) { double(content: { 'audio_id' => 10, 'options' => [{ 'redirect' => 'H', 'id' => '9' }] }.to_json) }

  before do
    stub_const('JrcContactCenter::PabxEntry', Class.new)
    allow(JrcContactCenter::PabxEntry).to receive(:where).with(account: account, origin: 'origin').and_return(entries)
    allow(entries).to receive(:exists?).and_return(false)
    allow(entries).to receive(:where).with(resource: %w[numbers ivr]).and_return(entries)
    allow(entries).to receive(:find_each).and_yield(item)
  end

  it 'refuses to break a local greeting, calendar, DID or linked queue' do
    stub_const('JrcContactCenter::Queue', Class.new)
    allow(JrcContactCenter::Queue).to receive(:where).with(account: account, external_ref: 'brd:queue:12').and_return(double(exists?: true))
    expect { guard.check!('C041', '12') }.to raise_error(JrcContactCenter::OperationError)
    expect { guard.check!('C009', '10') }.to raise_error(JrcContactCenter::OperationError)
    expect { guard.check!('C092', '9') }.to raise_error(JrcContactCenter::OperationError)
    allow(item).to receive(:content).and_return({ 'route_code' => 'P', 'route_ref' => '10' }.to_json)
    expect { guard.check!('C047', '10') }.to raise_error(JrcContactCenter::OperationError)
    expect { guard.check!('C009', '11') }.not_to raise_error
  end
end
