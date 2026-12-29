# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdResult do
  let(:mapping) { instance_double(Pabx::ScopeMapping) }

  before do
    allow(mapping).to receive(:matches?) { |value| value.to_s == '8' }
  end

  def result(id, fields = {})
    described_class.new(mapping, Pabx::BrdTransport.new(Pabx::BrdOperations.new(id), fields))
  end

  it 'projects a bounded CSV and checks its tenant even for an export' do
    reader = result('C104')
    csv = "id;accountcode;nome;secret;src\n3;8;Exemplo;hidden;1199991111\n"
    expect(reader.call(csv)).to eq(rows: [{ 'id' => '3', 'nome' => 'Exemplo', 'src' => '•••• 1111' }])
    expect { reader.call(csv.sub(';8;', ';9;')) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'only plays a recognized binary audio stream' do
    reader = result('C010', 'id' => '1')
    wav = "RIFF\x10\x00\x00\x00WAVEfmt ".b
    reply = { body: wav, content_type: 'audio/x-wav' }
    expect(reader.call(reply).dig(:media, :data)).to eq(Base64.strict_encode64(wav))
    expect { reader.call(reply.merge(body: '<html>')) }.to raise_error(Pabx::Error)
    expect { reader.call(reply.merge(content_type: 'text/html')) }.to raise_error(Pabx::Error)
  end

  it 'rejects queue totals when the echoed filters differ' do
    reader = result('C029', 'queue' => [5])
    filters = { 'accountcode' => 8, 'queues' => [5] }
    response = { 'status' => 'success', 'payload' => { 'status' => 'ok', 'filters' => filters }, 'totalAgentUnique' => 6 }
    expect(reader.call(response)[:rows].first['totalAgentUnique']).to eq('6')
    filters['queues'] = [9]
    expect { reader.call(response) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end
end
