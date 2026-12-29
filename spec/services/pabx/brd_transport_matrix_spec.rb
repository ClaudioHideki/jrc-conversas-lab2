# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdTransport do
  def fixture_field(key, type)
    return '192.0.2.1' if key == 'ip'
    return 'sample' if key == 'name'
    return key == 'hour_fin' ? '17:00' : '09:00' if type == 'time'

    { 'array' => [1, 2], 'object' => { '1' => '2' }, 'date' => '2026-12-01', 'boolean' => 'true', 'private' => 'synthetic-only' }.fetch(type, '1')
  end

  def example_input(operation)
    data = required_fields(operation)
    custom = { 'email' => 'sample@example.test', 'numero' => '11999999999', 'qtde' => '1', 'inicial' => '200',
               'ddd' => '11', 'pinCode' => '000111', 'arquive' => 'tts.mp3', 'arquivo' => 'sample.json', 'favicon' => 'icon.png',
               'sipPort' => '5060', 'link' => '/var/spool/asterisk/monitor/test.wav', 'funcionalidade' => '101' }
    data.merge!(custom.slice(*data.keys))
    prepare_special_fields(data, operation.id)
    %w[destino destino_out].each do |field|
      data["#{field}_ramal"] = 5 if data[field] == 'R'
    end
    data
  end

  def required_fields(operation)
    operation.spec.fetch('required', []).index_with do |key|
      operation.spec.dig('choices', key)&.first || fixture_field(key, operation.fields[key])
    end
  end

  def prepare_special_fields(data, id)
    data['key'] = "-----BEGIN PGP PUBLIC KEY BLOCK-----\nfixture\n-----END PGP PUBLIC KEY BLOCK-----" if id == 'C049'
    data['code'] = '000123' if id == 'A005'
    data['name'] = 'fixture' if %w[C108 C111].include?(id)
    return unless id == 'C118'

    data['type'] = 'number'
    data['numeros'] = '11999999999'
  end

  Pabx::BrdOperations::CATALOG.each_key do |id|
    it "constrains #{id} to the documented transport or its dedicated handler" do
      operation = Pabx::BrdOperations.new(id)
      unless operation.direct?
        expect { described_class.new(operation, {}) }.to raise_error(Pabx::Error, 'FORBIDDEN')
        next
      end
      command = described_class.new(operation, example_input(operation))
      expect(command.verb.to_s.upcase).to eq(operation.spec['method'])
      expect(command.path).to start_with('/api/v1/')
      expect(command.path).not_to match(/[{}]|synthetic-only/)
      expect(command.encode({})).to be_nil if command.verb == :get
      expect { described_class.new(operation, 'injected' => 'refuse') }.to raise_error(Pabx::Error)
    end
  end
end
