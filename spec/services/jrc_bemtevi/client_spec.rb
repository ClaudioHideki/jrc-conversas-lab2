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
    stub_request(:get, "#{host}/cobrancas?codcliente=42&abertas=0")
      .with(headers: headers, body: '{"codcliente":42,"abertas":0}').to_return(body: '[{"codcobranca":8}]')
    stub_request(:get, "#{host}/cobrancas?codcliente=42&abertas=1")
      .with(headers: headers, body: '{"codcliente":42,"abertas":1}').to_return(body: '[{"codcobranca":9}]')
    stub_request(:get, "#{host}/suportes?codcliente=42").with(headers: headers, body: '{"codcliente":42}')
                                                      .to_return(body: '{"data":[]}')
    stub_request(:get, "#{host}/cliente/voip?codcliente=42").with(headers: headers, body: '{}').to_return(body: '{"data":[]}')
    stub_request(:get, "#{host}/planos/login?codcliente=42").with(headers: headers, body: '{}').to_return(body: '{"data":[]}')
    stub_request(:get, "#{host}/radiosGrupo?codagenteexterno=5&username=user%40example.test")
      .with(headers: headers, body: '{}').to_return(body: '{"data":{"grupo":"Business"}}')

    %i[customers addresses plans].each { |endpoint| expect(client.fetch(endpoint)).to eq([]) }
    %i[emails phones subscriptions supports voip logins].each { |endpoint| expect(client.fetch(endpoint, customer_code: '42')).to eq([]) }
    expect(client.fetch(:bills)).to eq([{ 'codcobranca' => 9 }])
    expect(client.fetch(:paid_bills, customer_code: '42')).to eq([{ 'codcobranca' => 8 }])
    expect(client.fetch(:bills, customer_code: '42')).to eq([{ 'codcobranca' => 9 }])
    expect(client.fetch(:radius_groups, radius_agent_code: 5, username: 'user@example.test')).to eq([{ 'grupo' => 'Business' }])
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

  it 'accepts the specific missing email message as an empty email list' do
    stub_request(:get, "#{host}/cliente/email?codcliente=42")
      .to_return(body: '{"msg":"Nenhum cliente encontrado ou email encontrado."}').then
      .to_return(body: '{"msg":" NENHUM CLIENTE ENCONTRADO, NEM E-MAIL ENCONTRADO! "}')

    2.times { expect(client.fetch(:emails, customer_code: '42')).to eq([]) }
  end

  it 'preserves provider errors and does not accept the email message in other endpoints' do
    stub_request(:get, "#{host}/cliente/email?codcliente=42")
      .to_return(body: '{"msg":"Acesso negado à consulta de e-mail"}').then
      .to_return(body: '{"msg":"Nenhum cliente encontrado ou email encontrado","error":"Acesso negado"}')
    stub_request(:get, "#{host}/cliente/celular?codcliente=42")
      .to_return(body: '{"msg":"Nenhum cliente encontrado ou email encontrado"}')

    2.times do
      expect { client.fetch(:emails, customer_code: '42') }.to raise_error(described_class::Error, 'invalid_response')
    end
    expect { client.fetch(:phones, customer_code: '42') }.to raise_error(described_class::Error, 'invalid_response')
  end

  it 'recognizes scoped absence and keeps unknown responses as failures' do
    stub_request(:get, "#{host}/cliente/celular?codcliente=42")
      .to_return(body: '{"msg":"Nenhum cliente encontrado ou celular encontrado."}')
    stub_request(:get, "#{host}/cliente/planos?codcliente=42")
      .to_return(body: '{"msg":"Nenhum plano encontrado"}')
    stub_request(:get, "#{host}/cobrancas?codcliente=42&abertas=0").to_return(body: '{"msg":"Nenhuma cobrança encontrada."}')
    expect(client.fetch(:phones, customer_code: '42')).to eq([])
    expect(client.fetch(:subscriptions, customer_code: '42')).to eq([])
    expect(client.fetch(:paid_bills, customer_code: '42')).to eq([])
  end

  it 'requires a customer for paid charges and preserves the response size limit' do
    request = stub_request(:get, "#{host}/cobrancas?codcliente=42&abertas=0").to_return(body: '{"data":[]}')
    stub_const("JrcBemtevi::Client::MAX_RESPONSE_BYTES", 5)

    expect { client.fetch(:paid_bills) }.to raise_error(described_class::Error, 'invalid_response')
    expect { client.fetch(:paid_bills, customer_code: '42') }.to raise_error(described_class::Error, 'response_too_large') do |error|
      expect(error.source).to eq('/cobrancas?abertas=0')
    end
    expect(request).to have_been_requested.once
  end

  it 'returns safe errors for permission denial and refuses to forward credentials to redirects' do
    stub_request(:get, "#{host}/cliente").to_return(status: 403, body: 'credential in provider response').then
                                        .to_return(status: 302, headers: { 'Location' => 'https://elsewhere.example.test/cliente' })
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'invalid_token')
    expect { client.fetch(:customers) }.to raise_error(described_class::Error, 'invalid_origin')
    expect(a_request(:any, %r{elsewhere\.example\.test})).not_to have_been_made
  end
end
