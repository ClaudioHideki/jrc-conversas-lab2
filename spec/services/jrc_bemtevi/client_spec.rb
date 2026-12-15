# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcBemtevi::Client do
  let(:host) { 'https://bemtevi.example.test/bemtevi' }
  let(:integration) { instance_double(JrcBemtevi::Integration, base_url: host, token: 'synthetic-test-token') }
  let(:client) { described_class.new(integration) }
  let(:headers) { { 'token' => 'synthetic-test-token', 'Content-Type' => 'application/json' } }

  before { allow(Resolv).to receive(:getaddresses).with('bemtevi.example.test').and_return(['93.184.216.34']) }

  it 'sends the workbook request formats, including GET bodies and query parameters' do
    %w[cliente cliente/endereco planos].each do |path|
      stub_request(:get, "#{host}/#{path}").with(headers: headers, body: '{}').to_return(body: '{"data":[]}')
    end
    %w[email celular planos].each do |path|
      stub_request(:get, "#{host}/cliente/#{path}?codcliente=42").with(headers: headers, body: '{}')
                                                               .to_return(body: '{"data":[]}')
    end
    stub_request(:get, "#{host}/cobrancas").with(headers: headers, body: '{"abertas":1}')
                                         .to_return(body: '[{"codcobranca":9}]')

    %i[customers addresses plans].each { |endpoint| expect(client.fetch(endpoint)).to eq([]) }
    %i[emails phones subscriptions].each { |endpoint| expect(client.fetch(endpoint, customer_code: '42')).to eq([]) }
    expect(client.fetch(:bills)).to eq([{ 'codcobranca' => 9 }])
  end

  it 'distinguishes an empty response from invalid and partial responses' do
    get = stub_request(:get, "#{host}/cliente")
    get.to_return(body: '{"data":null}').then
       .to_return(body: '{"data":[],"success":false}').then
       .to_return(body: '{"data":[],"pagination":{"total":30}}')
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'invalid_response')
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'invalid_response')
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'incomplete_response')
  end

  it 'returns safe errors for permission denial and refuses to forward credentials to redirects' do
    stub_request(:get, "#{host}/cliente").to_return(status: 403, body: 'credential in provider response').then
                                        .to_return(status: 302, headers: { 'Location' => 'https://elsewhere.example.test/cliente' })
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'invalid_token')
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'invalid_origin')
    expect(a_request(:any, %r{elsewhere\.example\.test})).not_to have_been_made
  end
end
