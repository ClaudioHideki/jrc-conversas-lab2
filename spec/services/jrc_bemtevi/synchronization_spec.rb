# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcBemtevi::Synchronization do
  let(:account) { create(:account) }
  let(:issuer) { account.master_companies.create!(name: 'Issuer', relationship_type: 'internal') }
  let(:unit) { account.jrc_crm_business_units.create!(name: 'Unit', code: 'BE1', operating_company: issuer) }
  let(:company) { account.master_companies.create!(name: 'Customer', tax_id: '04.252.011/0001-10', relationship_type: 'customer') }
  let(:connection) do
    JrcBemtevi::Integration.create!(account: account, business_unit: unit, base_url: 'https://bemtevi.example.test',
                                    token: 'synthetic-test-token', enabled: true)
  end
  let(:client) { instance_double(JrcBemtevi::Client) }

  before do
    company
    allow(JrcBemtevi::Client).to receive(:new).and_return(client)
    fixture_rows = Array.new(11) do |index|
      { 'cod_cliente' => 100 + index, 'nome' => "Synthetic company #{index}", 'centralassinantesenha' => 'restricted',
        'cpfcnpj' => ['04252011000110', '11.222.333/0001-81', '11222333000181'][index] }
    end
    allow(client).to receive(:fetch).with(:customers).and_return(fixture_rows)
    allow(client).to receive(:fetch).with(:plans).and_return([{ 'codplano' => 'P1', 'nome' => 'Example plan', 'ssid' => 'restricted' }])
    allow(client).to receive(:fetch).with(:addresses).and_return([{ 'cod_cliente' => 100, 'rua' => 'Synthetic street', 'cod_cidade' => '1' }])
    billing_rows = Array.new(38) do |index|
      { 'cod_cliente' => 100 + (index % 4), 'codcobranca' => 70 + (index % 4), 'datavencimento' => '2026-12-18',
        'valorcobranca' => '54,90', 'codplano' => index.even? ? 'P1' : 'P2' }
    end
    billing_rows.last['codplano'] = 'P3'
    allow(client).to receive(:fetch).with(:bills).and_return(billing_rows)
    allow(client).to receive(:fetch).with(:paid_bills, customer_code: anything).and_return([])
    allow(client).to receive(:fetch).with(:paid_bills, customer_code: '100').and_return([
      { 'cod_cliente' => 100, 'codcobranca' => 80, 'datavencimento' => '2026-11-18', 'valorcobranca' => '12.50' },
      billing_rows.first
    ])
    %i[emails phones subscriptions voip supports logins].each do |endpoint|
      allow(client).to receive(:fetch).with(endpoint, customer_code: anything).and_return([])
    end
    allow(client).to receive(:fetch).with(:voip, customer_code: '100')
                   .and_return([{ 'accountcode' => 'VOIP1', 'domain' => 'voice.example.test', 'username' => 'restricted' }])
    allow(client).to receive(:fetch).with(:supports, customer_code: '100')
                   .and_return([{ 'codsuporte' => 20, 'titulo' => 'Synthetic support', 'datacadastro' => '2026-10-06', 'problema' => 'restricted' }])
    allow(client).to receive(:fetch).with(:emails, customer_code: '100')
                   .and_return([{ 'email' => 'contact@example.test', 'cli_clientes_codcliente' => 100 }])
    allow(client).to receive(:fetch).with(:subscriptions, customer_code: '100').and_return([
      { 'cod_plano' => 'P1', 'preco_cliente' => '10.50', 'data_ativacao' => '2026-10-02',
        'data_desativacao' => 'None', 'login' => 'restricted' }
    ])
  end

  it 'reads oversized open charges per customer and keeps paid and open documents set apart' do
    allow(client).to receive(:fetch).with(:bills).and_raise(JrcBemtevi::Client::Error, 'response_too_large')
    allow(client).to receive(:fetch).with(:bills, customer_code: anything).and_return([])
    allow(client).to receive(:fetch).with(:bills, customer_code: '101').and_return([
      { 'codcliente' => 101, 'codcobranca' => 99, 'datavencimento' => '2026-12-18', 'valorcobranca' => '54,90' }
    ])

    sync!
    expect(connection.reload.sync_state).to eq('succeeded')
    expect(client).to have_received(:fetch).with(:bills, customer_code: '110').once
    expect(connection.customers.find_by!(customer_code: '101').details['bills']).to contain_exactly(
      include('code' => '99', 'status' => 'open')
    )
    expect(connection.customers.find_by!(customer_code: '104').details['bills']).to eq([])
  end

  def sync!
    sync = described_class.new(connection)
    expect(sync.enqueue!).to be(true)
    JrcBemtevi::SynchronizeJob.perform_now(connection.id, connection.reload.run_id)
  end

  it 'updates all 11 records, links exact CNPJs and keeps one document per billing key across reruns' do
    sync!
    expect { sync! }.not_to change(JrcCustomers::Company, :count)
    expect(connection.reload).to have_attributes(sync_state: 'succeeded', sync_error: nil, synced_at: be_present)
    expect(connection.customers.count).to eq(11)
    expect(connection.customers.where(link_state: 'duplicate_cnpj').count).to eq(2)
    expect(connection.customers.find_by!(customer_code: '100').company_id).to eq(company.id)
    expect(connection.customers.sum { |row| row.details.fetch('bills').size }).to eq(5)

    data = connection.customers.find_by!(customer_code: '100').details
    expect(data['emails']).to eq(['contact@example.test'])
    expect(data['plans']).to contain_exactly(include('code' => 'P1', 'name' => 'Example plan', 'price_cents' => 1050,
                                                     'activated_on' => '2026-10-02', 'deactivated_on' => nil))
    expect(data['bills']).to contain_exactly(include('amount_cents' => 5490, 'status' => 'open'),
                                            include('amount_cents' => 1250, 'status' => 'paid'))
    expect(data['voip_accounts']).to eq([{ 'code' => 'VOIP1', 'domain' => 'voice.example.test' }])
    expect(data['support_records']).to eq([{ 'code' => '20', 'title' => 'Synthetic support', 'created_on' => '2026-10-06' }])
    expect(connection.customers.find_by!(customer_code: '101').details['bills'].first['plans'].pluck('code')).to match_array(%w[P2 P3])
    expect(connection.customers.find_by!(customer_code: '104').details).to include('bills' => [], 'plans' => [])
    expect(connection.customers.reload.map(&:details).to_json).not_to include('restricted')
  end

  it 'keeps a complete last snapshot when a later customer request fails' do
    sync!
    previous = connection.reload.synced_at
    previous_rows = connection.customers.order(:id).pluck(:details)
    error = JrcBemtevi::Client::Error.new('unavailable')
    error.source = '/cliente/planos'
    allow(client).to receive(:fetch).with(:subscriptions, customer_code: '110').and_raise(error)

    sync!
    expect(connection.reload).to have_attributes(sync_state: 'failed', sync_error: 'unavailable', synced_at: previous)
    expect(connection.sync_error_source).to eq('/cliente/planos')
    expect(connection.customers.order(:id).pluck(:details)).to eq(previous_rows)
  end

  it 'rejects a foreign billing document returned for a customer and preserves the previous snapshot' do
    sync!
    previous = connection.reload.synced_at
    allow(client).to receive(:fetch).with(:paid_bills, customer_code: '110').and_return([
      { 'cod_cliente' => 109, 'codcobranca' => 90, 'datavencimento' => '2026-11-01', 'valorcobranca' => '54,90' }
    ])

    sync!
    expect(connection.reload).to have_attributes(sync_state: 'failed', sync_error: 'invalid_response', synced_at: previous)
    expect(connection.sync_error_source).to eq('/cobrancas?abertas=0')
    expect(connection.customers.find_by!(customer_code: '110').details['bills']).to eq([])
  end

  it 'identifies the paid billing route when a document has an invalid due date' do
    allow(client).to receive(:fetch).with(:paid_bills, customer_code: '100').and_return([
      { 'cod_cliente' => 100, 'codcobranca' => 80, 'datavencimento' => '2026-02-30', 'valorcobranca' => '12.50' }
    ])

    sync!

    expect(connection.reload).to have_attributes(
      sync_state: 'failed', sync_error: 'invalid_response', sync_error_source: '/cobrancas?abertas=0'
    )
    expect(connection.customers).to be_empty
  end

  it 'identifies the plan route when a subscription has an invalid price' do
    allow(client).to receive(:fetch).with(:subscriptions, customer_code: '100').and_return([
      { 'cod_plano' => 'P1', 'preco_cliente' => 'invalid' }
    ])

    sync!

    expect(connection.reload).to have_attributes(
      sync_state: 'failed', sync_error: 'invalid_response', sync_error_source: '/cliente/planos'
    )
  end

  it 'publishes VoIP codes with display characters and excludes subscriber credentials' do
    allow(client).to receive(:fetch).with(:voip, customer_code: '100').and_return([
      { 'accountcode' => 'Filial São Paulo (01) #2', 'domain' => 'voice.example.test', 'username' => 'restricted' },
      { 'codconta' => '001.0', 'domain' => 'voice.example.test' },
      { 'accountcode' => 'Filial São Paulo (01) #2', 'domain' => 'voice.example.test' }
    ])

    sync!

    expect(connection.reload).to have_attributes(sync_state: 'succeeded', sync_error: nil)
    expect(connection.customers.count).to eq(11)
    expect(connection.customers.find_by!(customer_code: '100').details['voip_accounts']).to contain_exactly(
      { 'code' => 'Filial São Paulo (01) #2', 'domain' => 'voice.example.test' },
      { 'code' => '001', 'domain' => 'voice.example.test' }
    )
  end

  it 'uses the configured Radius agent and publishes groups without saving subscriber logins' do
    connection.update!(radius_agent_code: 19)
    allow(client).to receive(:fetch).with(:logins, customer_code: '100')
                   .and_return([{ 'login' => 'restricted' }])
    expect(client).to receive(:fetch).with(:radius_groups, radius_agent_code: 19, username: 'restricted')
                                    .and_return([{ 'grupo' => 'Business' }, { 'grupo' => 'Business' }])

    sync!
    data = connection.customers.find_by!(customer_code: '100').details
    expect(data['radius_groups']).to eq(['Business'])
    expect(data.to_json).not_to include('restricted')
  end

  it 'schedules one run and retries only recoverable failures after the retry interval' do
    schedule = JrcBemtevi::ScheduleJob.new
    expect { schedule.perform }.not_to have_enqueued_job(JrcBemtevi::SynchronizeJob)
    connection.update!(automatic_sync: true)
    expect { 2.times { schedule.perform } }.to have_enqueued_job(JrcBemtevi::SynchronizeJob).once

    connection.reload.update!(sync_state: 'failed', sync_error: 'rate_limited', requested_at: 10.minutes.ago)
    expect { schedule.perform }.not_to have_enqueued_job(JrcBemtevi::SynchronizeJob)
    connection.update!(requested_at: 2.hours.ago)
    expect { schedule.perform }.to have_enqueued_job(JrcBemtevi::SynchronizeJob)

    connection.reload.update!(sync_state: 'failed', sync_error: 'invalid_token', requested_at: 2.days.ago)
    expect { schedule.perform }.not_to have_enqueued_job(JrcBemtevi::SynchronizeJob)
  end

  it 'does not enqueue two runs or publish a queued run after credentials change' do
    sync = described_class.new(connection)
    expect(sync.enqueue!).to be(true)
    run_id = connection.reload.run_id
    expect(sync.enqueue!).to be(false)
    connection.update!(token: 'synthetic-replacement')
    expect(client).not_to receive(:fetch)

    JrcBemtevi::SynchronizeJob.perform_now(connection.id, run_id)
    expect(connection.reload).to have_attributes(synced_at: nil, sync_state: 'idle')
  end
end
