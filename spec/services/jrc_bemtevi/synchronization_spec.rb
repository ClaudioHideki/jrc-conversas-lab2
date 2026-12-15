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
    %i[emails phones subscriptions].each do |endpoint|
      allow(client).to receive(:fetch).with(endpoint, customer_code: anything).and_return([])
    end
    allow(client).to receive(:fetch).with(:emails, customer_code: '100')
                   .and_return([{ 'email' => 'contact@example.test', 'cli_clientes_codcliente' => 100 }])
    allow(client).to receive(:fetch).with(:subscriptions, customer_code: '100').and_return([
      { 'cod_plano' => 'P1', 'preco_cliente' => '10.50', 'data_ativacao' => '2026-10-02',
        'data_desativacao' => 'None', 'login' => 'restricted' }
    ])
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
    expect(connection.customers.sum { |row| row.details.fetch('bills').size }).to eq(4)

    data = connection.customers.find_by!(customer_code: '100').details
    expect(data['emails']).to eq(['contact@example.test'])
    expect(data['plans']).to contain_exactly(include('code' => 'P1', 'name' => 'Example plan', 'price_cents' => 1050,
                                                     'activated_on' => '2026-10-02', 'deactivated_on' => nil))
    expect(data['bills']).to contain_exactly(include('amount_cents' => 5490))
    expect(connection.customers.find_by!(customer_code: '101').details['bills'].first['plans'].pluck('code')).to match_array(%w[P2 P3])
    expect(connection.customers.find_by!(customer_code: '104').details).to include('bills' => [], 'plans' => [])
    expect(connection.customers.reload.map(&:details).to_json).not_to include('restricted')
  end

  it 'keeps a complete last snapshot when a later customer request fails' do
    sync!
    previous = connection.reload.synced_at
    previous_rows = connection.customers.order(:id).pluck(:details)
    allow(client).to receive(:fetch).with(:subscriptions, customer_code: '110')
                   .and_raise(JrcBemtevi::Client::Error, 'unavailable')

    sync!
    expect(connection.reload).to have_attributes(sync_state: 'failed', sync_error: 'unavailable', synced_at: previous)
    expect(connection.customers.order(:id).pluck(:details)).to eq(previous_rows)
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
