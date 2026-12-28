# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdCatalog do
  let(:integration) { instance_double(TelephonyIntegration, pabx_settings: { 'expected_tenant' => '8', 'technical_identity' => 'tenant_prefix' }) }
  let(:catalog) { described_class.new(Pabx::ScopeMapping.new(integration)) }
  let(:client) { instance_double(Pabx::Client) }
  let(:path) { '/api/v1/admin/ramais' }
  let(:total) { 40 }
  let(:per_page) { 50 }
  let(:private_keys) { %w[secret md5secret remotesecret password pass_web two_factor_secret two_factor_recovery_codes remember_token] }
  let(:records) do
    Array.new(total) do |i|
      { 'id' => i + 1, 'accountcode' => 8, 'name' => "8#{1000 + i}", 'alias' => "Extension #{i}", 'alias_name' => "Team #{i}" }
        .merge(private_keys.index_with { 'sensitive-fixture' })
    end
  end

  let(:first) { response_page(1) }

  def response_page(number)
    { 'ramais' => { 'current_page' => number, 'last_page' => [(total.to_f / per_page).ceil, 1].max,
                    'per_page' => per_page, 'total' => total, 'data' => records.slice((number - 1) * per_page, per_page) },
      'status' => { '81000' => { 'secret' => 'sensitive-fixture' } }, 'config' => { 'password' => 'sensitive-fixture' }, 'ramais_status' => {} }
  end

  before { allow(client).to receive(:request).with(:get, path).and_return(first) }

  it 'reads all 40 extensions and keeps only the approved fields, including in probe inputs' do
    items, originals = catalog.validated_pairs(client, 'extensions')
    expect(items.pluck(:id)).to eq((1..40).map(&:to_s))
    expect(items.first).to eq(id: '1', name: '1000')
    expect(originals.first.keys).to match_array(%w[id name accountcode alias alias_name])
    expect([items, originals].to_json).not_to include('sensitive-fixture')
    page = catalog.fetch(client, 'extensions', page: 1)
    expect(page[:rows].size).to eq(40)
    expect(page[:rows].first).to eq(id: '1', name: '1000', label: 'Team 0')
    expect(page.to_json).not_to include('sensitive-fixture')
  end

  it 'keeps legacy arrays with optional accountcodes and a global success indicator' do
    first.replace('ramais' => [{ 'id' => '1', 'alias' => '001', 'secret' => 'sensitive-fixture' }], 'status' => 'success')
    expect(catalog.fetch(client, 'extensions')).to eq([{ id: '1', name: '001' }])
    first['ramais'].first['accountcode'] = 9
    expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'preserves an alias when the configured technical prefix does not match' do
    records.first['name'] = '91000'
    expect(catalog.fetch(client, 'extensions').first[:name]).to eq('Extension 0')
  end

  it 'rejects nested objects in permitted fields without exposing the payload' do
    records.first['alias_name'] = { 'password' => 'sensitive-fixture' }
    expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE') do |error|
      expect(error.full_message).not_to include('sensitive-fixture')
    end
  end

  it 'does not extend the status-map exception to queues' do
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-queue').and_return('status' => {}, 'queues' => [])
    expect { catalog.fetch(client, 'queues') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
  end

  it 'rejects missing or foreign accountcodes on every paginated row' do
    [nil, '80', [], {}].each do |code|
      records.last['accountcode'] = code
      expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    end
    records.last.delete('accountcode')
    expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'rejects malformed identifiers and aliases even when the technical name is valid' do
    original = records.first.dup
    { 'id' => [nil, '0', '1.5', '2'], 'alias' => [nil, 123, ' ', "1\n2", 'x' * 121] }.each do |key, values|
      values.each do |value|
        records.first.replace(original.merge(key => value))
        expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
      end
    end
  end

  it 'rejects explicit failures even alongside a valid page or legacy array' do
    [{ 'status' => false }, { 'status' => 'error' }, { 'success' => false }, { 'error' => 'failure' },
     { 'errors' => ['failure'] }, { 'status' => { 'error' => true } }].each do |error|
      first.replace(response_page(1).merge(error))
      expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
      first['ramais'] = records
      expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
    end
  end

  it 'rejects missing, nonnumeric and inconsistent pagination metadata' do
    %w[current_page per_page total last_page data].each do |key|
      first.replace(response_page(1))['ramais'].delete(key)
      expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
    end
    { 'current_page' => 2, 'per_page' => 0, 'last_page' => 3, 'total' => '40', 'data' => {} }.each do |key, value|
      first.replace(response_page(1))['ramais'][key] = value
      expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
    end
  end

  context 'with an empty catalog' do
    let(:total) { 0 }

    it 'allows the empty first page' do
      expect(catalog.fetch(client, 'extensions')).to eq([])
    end
  end

  context 'when the provider has multiple pages' do
    let(:total) { 65 }
    let(:per_page) { 30 }
    let(:second) { response_page(2) }
    let(:third) { response_page(3) }

    before do
      first['ramais']['next_page_url'] = 'https://invalid.example.test/not-used'
      allow(client).to receive(:request).with(:get, "#{path}?page=2").and_return(second)
      allow(client).to receive(:request).with(:get, "#{path}?page=3").and_return(third)
    end

    it 'reads numerical pages before sorting, excluding another unit and applying the UI page limit' do
      records.reverse!
      first.replace(response_page(1))
      second.replace(response_page(2))
      third.replace(response_page(3))
      page = catalog.fetch(client, 'extensions', page: 2, excluded: ['1'])
      expect(page[:pages]).to eq(2)
      expect(page[:rows].pluck(:id)).to eq((52..65).map(&:to_s))
      expect(page[:ids].size).to eq(65)
      expect(client).to have_received(:request).exactly(3).times
    end

    it 'rejects duplicate IDs across pages and fails closed even for a first-page preview' do
      third['ramais']['data'].last['id'] = '1'
      expect { catalog.fetch(client, 'extensions', page: 1) }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
    end

    it 'rejects a foreign tenant on the last page before returning any records' do
      records.last['accountcode'] = 9
      expect { catalog.fetch(client, 'extensions', page: 1) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    end

    it 'rejects a change of format, page number, total, size, truncation or explicit failure' do
      [response_page(1), { 'ramais' => records }, response_page(2).merge('success' => false)].each do |payload|
        second.replace(payload)
        expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
      end
      { 'per_page' => 31, 'total' => 66, 'last_page' => 2, 'data' => [], 'status' => 'error' }.each do |key, value|
        second.replace(response_page(2))['ramais'][key] = value
        expect { catalog.fetch(client, 'extensions') }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
      end
    end
  end

  context 'with the authenticated read adapter', :pabx do
    let(:account) { create(:account) }
    let(:real_integration) do
      create(:telephony_integration, account: account, pabx_settings: pabx_settings,
                                     pabx_username: 'synthetic-user', pabx_password: 'synthetic-password')
    end
    let(:total) { 51 }
    let(:endpoint) { "https://pbx.example.test#{path}" }
    let(:auth) { { 'Authorization' => 'Bearer synthetic-bearer' } }
    let(:dashboard) { { 'status' => 'ok', 'accountcode' => 8 } }

    around do |example|
      with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => account.id.to_s) { example.run }
    end

    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      allow(Resolv).to receive(:getaddresses).with('pbx.example.test').and_return(['93.184.216.34'])
      stub_request(:post, 'https://pbx.example.test/api/v1/auth/login').to_return(body: { token: 'synthetic-bearer' }.to_json)
      stub_request(:get, 'https://pbx.example.test/api/v1/admin/dashboard-extension').with(headers: auth).to_return { { body: dashboard.to_json } }
      stub_request(:get, endpoint).with(headers: auth).to_return(body: first.to_json)
      stub_request(:get, "#{endpoint}?page=2").with(headers: auth).to_return(body: response_page(2).to_json)
    end

    it 'uses the same HTTPS session for dashboard and both pages' do
      result = Pabx::BrdInventory.new(account).catalog('extensions', real_integration, page: 2)
      expect(result[:rows]).to eq([{ id: '51', name: '1050', label: 'Team 50' }])
      expect(a_request(:post, 'https://pbx.example.test/api/v1/auth/login')).to have_been_made.once
      expect(a_request(:get, "#{endpoint}?page=2")).to have_been_made.once
    end

    it 'does not read the first page if the dashboard belongs to another tenant' do
      dashboard['accountcode'] = 9
      expect { Pabx::BrdInventory.new(account).catalog('extensions', real_integration) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
      expect(a_request(:get, endpoint)).not_to have_been_made
    end

    it 'discards all pages if a renewed token no longer matches the dashboard session' do
      stub_request(:post, 'https://pbx.example.test/api/v1/auth/login')
        .to_return(body: { token: 'synthetic-bearer' }.to_json).then.to_return(body: { token: 'renewed' }.to_json)
      stub_request(:get, "#{endpoint}?page=2").with(headers: auth).to_return(status: 401)
      stub_request(:get, "#{endpoint}?page=2").with(headers: { 'Authorization' => 'Bearer renewed' }).to_return(body: response_page(2).to_json)
      expect { Pabx::BrdInventory.new(account).catalog('extensions', real_integration) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    end
  end
end
