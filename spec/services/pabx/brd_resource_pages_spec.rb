# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdResourcePages do
  let(:integration) { instance_double(TelephonyIntegration, pabx_settings: { 'expected_tenant' => '17' }) }
  let(:catalog) { Pabx::BrdCatalog.new(Pabx::ScopeMapping.new(integration)) }
  let(:client) { instance_double(Pabx::Client) }

  def page(rows, current = 1, total = rows.size)
    { 'data' => rows, 'last_page' => [1, (total / 50.0).ceil].max, 'current_page' => current, 'total' => total, 'per_page' => 50 }
  end

  def read(type, rows)
    allow(client).to receive(:request).and_return(page(rows))
    catalog.fetch(client, type, page: 1)[:rows]
  end

  it 'accepts either dashboard location and requires agreement' do
    [{ 'accountcode' => 17 }, { 'filters' => { 'accountcode' => 17 } },
     { 'accountcode' => 17, 'filters' => { 'accountcode' => '17' } }].each do |data|
      expect(Pabx::ScopeMapping.dashboard(data)['accountcode']).to eq(17)
    end
    [{}, { 'accountcode' => 17, 'filters' => { 'accountcode' => '18' } }, { 'accountcode' => 17, 'status' => 'error' }].each do |data|
      expect { Pabx::ScopeMapping.dashboard(data) }.to raise_error(Pabx::Error)
    end
  end

  it 'reads 11 DIDs without inventing T destinations' do
    rows = Array.new(11) { |i| { 'id' => i + 1, 'accountcode' => 17, 'alias' => "555000#{i}", 'password' => 'discard-me' } }
    rows.first(4).each { |row| row.merge!('via' => 'T', 'forward_alias' => 4) }
    rows[4].merge!('via' => 'R', 'forward_alias' => 31)
    items = read('numbers', rows)
    expect(items.size).to eq(11)
    expect(items[4]).to include(route_code: 'R', route_ref: '31')
    expect(items.count { |item| item[:route_ref] }).to eq(1)
    expect(items.to_json).not_to include('discard-me')
  end

  it 'reads three menus and fifteen options and rejects a foreign nested destination' do
    names = %w[Operadora Multitask Construtora]
    menus = [6, 6, 3].each_with_index.map do |count, i|
      options = Array.new(count) do |n|
        { 'opcao' => n + 1, 'redir' => i == 2 ? 'R' : 'Q',
          'destino' => { 'tipo' => i == 2 ? 'SIP' : 'QUEUE', 'id' => i.zero? ? n + 1 : 4, 'password' => 'discard-me' } }
      end
      { 'id' => i + 1, 'accountcode' => 17, 'nome' => names.fetch(i), 'opcoes' => options }
    end
    result = read('ivr', menus)
    expect(result.pluck(:options).flatten.size).to eq(15)
    expect(result.to_json).not_to include('discard-me')
    menus.first['opcoes'].first['destino']['accountcode'] = 18
    expect { read('ivr', menus) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'allows empty hours and an audio catalog with aud and moh' do
    expect(read('hours', [])).to be_empty
    rows = Array.new(6) { |i| { 'id' => i + 1, 'alias' => "Sample #{i}", 'type' => i.even? ? 'aud' : 'moh', 'accountcode' => 17 } }
    expect(read('audio', rows).pluck(:kind)).to eq(%w[aud moh aud moh aud moh])
  end

  it 'checks the last page, tenant and duplicate IDs without following links' do
    rows = Array.new(51) { |i| { 'id' => i + 1, 'accountcode' => 17, 'alias' => "Sample #{i}" } }
    first = page(rows.take(50), 1, 51).merge('next_page_url' => 'unused')
    last = page(rows.last(1), 2, 51)
    allow(client).to receive(:request).with(:get, '/api/v1/admin/audios').and_return(first)
    allow(client).to receive(:request).with(:get, '/api/v1/admin/audios?page=2').and_return(last)
    expect(catalog.fetch(client, 'audio').size).to eq(51)
    rows.last['id'] = 1
    expect { catalog.fetch(client, 'audio') }.to raise_error(Pabx::Error)
    rows.last.delete('accountcode')
    expect { catalog.fetch(client, 'audio') }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    last['current_page'] = 1
    expect { catalog.fetch(client, 'audio') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
  end
end
