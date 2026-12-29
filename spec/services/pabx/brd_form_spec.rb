# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdForm do
  def form(id, fields)
    described_class.new(Pabx::BrdOperations.new(id), fields).call
  end

  it 'keeps leading zeros in PINs and refuses unexpected characters or oversized codes' do
    fields = { 'pinDesc' => 'Financeiro 1', 'pinCode' => '000123' }
    expect(form('C070', fields)).to eq(fields)
    %w[1234567 -1 1x].each do |code|
      expect { form('C070', fields.merge('pinCode' => code)) }.to raise_error(Pabx::Error)
    end
  end

  it 'limits bulk requests to a maximum of 90 calendar days including both endpoints' do
    dates = { 'datainicial' => '2026-01-01', 'datafinal' => '2026-03-31' }
    expect(form('C105', dates)).to eq(dates)
    expect { form('C105', dates.merge('datafinal' => '2026-04-01')) }.to raise_error(Pabx::Error)
    expect { form('C105', dates.merge('datafinal' => '2025-12-31')) }.to raise_error(Pabx::Error)
  end

  it 'rejects private key blocks before transport' do
    fields = { 'name' => 'Test', 'email' => 'agent@example.test', 'key' => '-----BEGIN PGP PRIVATE KEY BLOCK-----' }
    expect { form('C049', fields) }.to raise_error(Pabx::Error)
  end

  it 'supports a CSV or typed numbers and refuses duplicated destinations' do
    values = { 'type' => 'csv', 'mensagem' => 'Amostra', 'arquivo' => "11111111111\n22222222222\n" }
    expect(form('C118', values)).to eq(values)
    expect { form('C118', values.merge('numeros' => '11111111111')) }.to raise_error(Pabx::Error)
    expect { form('C118', values.merge('arquivo' => "11111111111\n11111111111")) }.to raise_error(Pabx::Error)
    expect { form('C116', 'numero' => '11111111111,22222222222') }.not_to raise_error
    expect { form('C117', 'numero' => '11111111111', 'mensagem' => 'x' * 161) }.to raise_error(Pabx::Error)
  end

  it 'never sends an unspecified file path to the speech service' do
    expect { form('C055', 'arquive' => '../audio.wav', 'name_arquive' => 'Name') }.to raise_error(Pabx::Error)
    expect { form('C054', 'text' => 'Hello', 'language' => 'pt', 'voice' => 'Test', 'arquive' => 'prior') }.to raise_error(Pabx::Error)
  end

  it 'rejects duplicate order positions and malformed blacklist numbers' do
    expect { form('C098', 'order' => { '1' => 2, '2' => 2 }) }.to raise_error(Pabx::Error)
    expect { form('C016', 'numero' => 'call-me') }.to raise_error(Pabx::Error)
  end
end
