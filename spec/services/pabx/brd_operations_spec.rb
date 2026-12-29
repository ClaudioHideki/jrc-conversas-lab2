# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdOperations do
  let(:catalog) { described_class::CATALOG }
  let(:form) { { 'id' => '123', 'web' => 'S', 'webrtc' => 'webrtc', 'password' => 'synthetic-password' } }

  it 'has a unique operation for every distinct verb and path' do
    expect(catalog.size).to eq(236)
    expect(catalog.values.map { |row| row.values_at('method', 'path') }.uniq.size).to eq(236)
    expect(catalog.keys.grep(/\AC/).size).to eq(129)
    catalog.each do |id, record|
      operation = described_class.new(id)
      expect(record['path']).to start_with('/api/v1/')
      expect(record.fetch('required', []) - operation.fields.keys).to be_empty
      expect(record.fetch('query', []) - operation.fields.keys).to be_empty
      expect(record['mode']).to(satisfy { |mode| %w[native restricted read write].include?(mode) })
    end
  end

  it 'keeps the existing publication path exclusive and denies unknown operations' do
    expect { described_class.new('https://invalid.test') }.to raise_error(Pabx::Error)
    expect { described_class.new('C077').prepare(form) }.to raise_error(Pabx::Error, 'FORBIDDEN')
  end

  it 'routes Web separately, keeping the credential out of the URL and inspect' do
    command = Pabx::BrdTransport.new(described_class.new('C084'), form)
    expect(command.path).to eq('/api/v1/admin/ramais/webupdate/123')
    expect(command.verb).to eq(:put)
    expect(JSON.parse(command.encode({}))).to eq(form.except('id'))
    expect(command.inspect).not_to include('synthetic-password')
  end

  it 'blocks path traversal, secret injection, invalid toggle and short credentials' do
    [{ 'id' => '../' }, { 'secret' => 'ignored' }, { 'web' => 'Y' }, { 'password' => 'short' }].each do |changes|
      expect { described_class.new('C084').prepare(form.merge(changes)) }.to raise_error(Pabx::Error)
    end
  end

  it 'validates bounded contiguous extension ranges' do
    batch = { 'qtde' => '3', 'inicial' => '3100', 'final' => '3102', 'ddd' => '11', 'gravacao' => 'Y', 'mediaencryption' => 'y', 'tronco' => 7 }
    expect { described_class.new('C076').prepare(batch.except('tronco')) }.to raise_error(Pabx::Error)
    expect(described_class.new('C076').prepare(batch)['qtde']).to eq(3)
    expect { described_class.new('C076').prepare(batch.merge('final' => '3120')) }.to raise_error(Pabx::Error)
  end

  it 'checks both temporal routes, breaks and self references' do
    rule = { 'nome' => 'Expediente', 'destino' => 'R', 'destino_ramal' => '3', 'destino_out' => 'U', 'destino_out_ura' => '1',
             'semana' => [1, 2], 'hour_ini' => '08:00', 'hour_fin' => '17:00', 'break_ini' => '12:00', 'break_fin' => '13:00' }
    operation = described_class.new('C090')
    expect(operation.prepare(rule)['semana']).to eq([1, 2])
    expect { operation.prepare(rule.except('destino_out_ura')) }.to raise_error(Pabx::Error)
    expect { operation.prepare(rule.merge('break_fin' => '18:00')) }.to raise_error(Pabx::Error)
    looped = rule.except('destino_ramal').merge('id' => '3', 'destino' => 'T', 'destino_time' => '3')
    expect { described_class.new('C091').prepare(looped) }.to raise_error(Pabx::Error)
  end
end
