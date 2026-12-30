# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdOperatorProbe do
  let(:client) { instance_double(Pabx::BrdOperatorClient) }
  let(:mapping) { instance_double(Pabx::ScopeMapping, accountcode: '720') }
  let(:did) { { 'id' => 3911, 'alias' => '00002000001', 'obs' => 'Suporte' } }
  let(:creation) { did.except('id').merge('accountcode' => 720) }
  let(:context) { { 'id' => 27, 'context' => 'synthetic', 'name' => 'Teste', 'status' => 'inactive' } }

  def probe(id, fields)
    command = Pabx::BrdTransport.new(Pabx::BrdOperations.new(id), fields)
    described_class.new(client, mapping, command)
  end

  before { allow(mapping).to receive(:matches?) { |code| code.to_s == '720' } }

  it 'uses the mapped customer to find a DID and checks its changed description privately' do
    reader = probe('A056', creation.merge('id' => 3911, 'obs' => 'Novo'))
    rows = [[did.merge('secret' => 'never')], [did.merge('obs' => 'Novo')]]
    expect(client).to receive(:perform_operation).twice do |req|
      expect([req.verb, req.path]).to eq([:get, '/api/v1/admin/alias/720'])
      rows.shift
    end
    expect(reader.before.keys).to eq([:snapshot])
    expect(reader.after({})).to eq('confirmed')
  end

  it 'rejects missing, ambiguous or cross-account DIDs before a deletion' do
    reader = probe('A057', 'id' => 3911)
    [[], [did, did], [did, did.merge('id' => 94)], [did.merge('accountcode' => 21)], { 'data' => nil }].each do |rows|
      allow(client).to receive(:perform_operation).and_return(rows)
      expect { reader.before }.to raise_error(Pabx::Error)
    end
  end

  it 'does not confirm a deletion if the number remains on the same or another ID' do
    reader = probe('A057', 'id' => 3911)
    allow(client).to receive(:perform_operation).and_return([did], [did], [did.merge('id' => 42)], [])
    reader.before
    expect(reader.after({})).to eq('uncertain')
    expect(reader.after({})).to eq('uncertain')
    expect(reader.after({})).to eq('confirmed')
  end

  it 'does not treat an empty directory as deletion of one among multiple numbers' do
    reader = probe('A057', 'id' => 3911)
    allow(client).to receive(:perform_operation).and_return([did, did.merge('id' => 42, 'alias' => '00002000002')], [])
    reader.before
    expect(reader.after({})).to eq('uncertain')
  end

  it 'requires the new identifier and an independent match before allowing import' do
    reader = probe('A055', creation)
    allow(client).to receive(:perform_operation).and_return([], [did])
    reader.before
    expect(reader.after({})).to eq('accepted')
    expect(reader.after('id' => 23)).to eq('uncertain')
    expect(reader.created_id).to be_nil
    expect(reader.after(did)).to eq('confirmed')
    expect(reader.created_id).to eq('3911')
  end

  it 'checks every page for an existing alias, with numeric pagination only' do
    paths = []
    allow(client).to receive(:perform_operation) do |req|
      paths << req.path
      row = paths.one? ? did.merge('id' => 1, 'alias' => '0000008') : did
      { 'meta' => { 'current_page' => paths.size, 'last_page' => 2, 'per_page' => 1, 'total' => 2 }, 'data' => [row] }
    end
    expect { probe('A055', creation).before }.to raise_error(Pabx::Error)
    expect(paths).to eq(['/api/v1/admin/alias/720', '/api/v1/admin/alias/720?page=2'])
  end

  it 'confirms creation and changes of context by the independent context directory' do
    add = probe('A048', context.except('id'))
    change = probe('A049', context.merge('name' => 'Editado'))
    allow(client).to receive(:perform_operation).and_return([], [context], [context], [context.merge('name' => 'Editado')])
    add.before
    expect(add.after('data' => context)).to eq('confirmed')
    change.before
    expect(change.after({})).to eq('confirmed')
  end

  it 'checks that activation and deactivation affect the requested context only' do
    on = probe('A050', 'id' => 27)
    off = probe('A051', 'id' => 27)
    active = context.merge('status' => 'active')
    replies = [[context], [context], [active], [active], [context]]
    allow(client).to receive(:perform_operation) do |req|
      expect(req.path).to eq('/api/v1/admin/contextos')
      { 'data' => replies.shift }
    end
    on.before
    expect(on.after({})).to eq('uncertain')
    expect(on.after({})).to eq('confirmed')
    off.before
    expect(off.after({})).to eq('confirmed')
  end

  it 'rejects partial and ambiguous lists instead of treating missing DIDs as deleted' do
    page = { 'current_page' => 1, 'last_page' => 1, 'per_page' => 30, 'total' => 0 }
    [{ 'links' => { 'next' => 'invalid' } }, { 'meta' => {} }, page.merge('meta' => page)].each do |response|
      reader = probe('A057', 'id' => 3911)
      allow(client).to receive(:perform_operation).and_return([did], response.merge('data' => []))
      reader.before
      expect { reader.after({}) }.to raise_error(Pabx::Error)
    end
  end

  it 'rejects an undocumented status' do
    expect { probe('A049', context.merge('status' => 'other')) }.to raise_error(Pabx::Error)
  end
end
