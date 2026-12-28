require 'rails_helper'

RSpec.describe Pabx::Provider, :pabx do
  let(:integration) { create(:telephony_integration, pabx_settings: pabx_settings, pabx_username: 'synthetic-user', pabx_password: 'synthetic-password') }
  let(:client) { instance_double(Pabx::Client) }
  let(:provider) { described_class.new(integration) }
  before do
    allow(Pabx::Client).to receive(:new).with(integration).and_return(client)
    allow(client).to receive(:with_verified_session).and_yield
  end

  describe '#monitor_waiting_calls' do
    let(:path) { '/api/v1/admin/dashboard-queue/search' }
    let(:response) do
      { 'status' => 'success', 'waitingCalls' => 2,
        'payload' => { 'status' => 'ok', 'filters' => { 'queues' => ['1', 2], 'accountcode' => '8' } } }
    end

    it 'accepts a count only for the same requested queues' do
      allow(client).to receive(:request).with(:post, path, { 'queue' => [2, 1] }, recording: false).and_return(response)

      expect(provider.monitor_waiting_calls([2, 1])).to eq(2)
    end

    it 'rejects a response scoped to a different tenant' do
      response['payload']['filters']['accountcode'] = '12'
      allow(client).to receive(:request).with(:post, path, { 'queue' => [1, 2] }, recording: false).and_return(response)

      expect(provider.monitor_waiting_calls([1, 2])).to be_nil
    end

    it 'rejects a response missing the requested queues' do
      allow(client).to receive(:request).with(:post, path, { 'queue' => [2] }, recording: false).and_return(response)

      expect(provider.monitor_waiting_calls([2])).to be_nil
    end
  end

  it 'keeps the configured expected tenant when the returned accountcode differs' do
    allow(Pabx::Client).to receive(:new).and_call_original
    allow(Resolv).to receive(:getaddresses).with('pbx.example.test').and_return(['93.184.216.34'])
    stub_request(:post, 'https://pbx.example.test/api/v1/auth/login').to_return(body: { token: 'synthetic-token' }.to_json)
    stub_request(:get, 'https://pbx.example.test/api/v1/admin/dashboard-extension').to_return(body: { accountcode: '12' }.to_json)
    result = Pabx::Diagnostics.new(integration).call
    expect(result).to include(expected_tenant: '8', returned_accountcode: '12', tenant_compatible: false,
                              error: 'TENANT_MISMATCH', overall: 'blocked_scope', cdr: 'blocked_scope', recordings: 'blocked_scope')
    expect(integration.reload.pabx_settings['expected_tenant']).to eq('8')
    expect(a_request(:get, 'https://pbx.example.test/api/v1/admin/ramais')).not_to have_been_made
  end

  it 'reports technical state and a missing registry without querying CDR or recordings' do
    allow(Pabx::Client).to receive(:new).and_call_original
    allow(Resolv).to receive(:getaddresses).with('pbx.example.test').and_return(['93.184.216.34'])
    stub_request(:post, 'https://pbx.example.test/api/v1/auth/login').to_return(body: { token: 'synthetic-token' }.to_json)
    stub_request(:get, 'https://pbx.example.test/api/v1/admin/dashboard-extension')
      .to_return(body: { accountcode: '8', statusMap: { '81410' => { status: 'FREE' } } }.to_json)
    stub_request(:get, 'https://pbx.example.test/api/v1/admin/ramais').to_return(body: '[]')
    stub_request(:post, 'https://pbx.example.test/api/v1/admin/ramais/search').to_return(status: 404)
    expect(Pabx::Diagnostics.new(integration).call).to include(
      tenant_compatible: true, extension: '1410', technical_extension: '81410', technical_status: 'FREE',
      extension_registry: 'partial', extension_search: 'NOT_FOUND', cdr: 'not_checked', recordings: 'not_checked', external_homologation: 'pending'
    )
    expect(a_request(:post, %r{/relatorio-cdr/search})).not_to have_been_made
    expect(a_request(:get, %r{/gravacoes-solicitadas})).not_to have_been_made
  end

  it 'passes documented CDR filters with bounded page numbers and human extension' do
    allow(Pabx::Client).to receive(:new).and_call_original
    allow(Resolv).to receive(:getaddresses).with('pbx.example.test').and_return(['93.184.216.34'])
    stub_request(:post, 'https://pbx.example.test/api/v1/auth/login').to_return(body: { token: 'synthetic-token' }.to_json)
    stub_request(:get, 'https://pbx.example.test/api/v1/admin/dashboard-extension').to_return(body: { accountcode: '8' }.to_json)
    request = stub_request(:post, 'https://pbx.example.test/api/v1/admin/relatorio-cdr/search')
              .with(body: hash_including('ramais' => '1410', 'paginacao' => 20, 'page' => 2,
                                        'datainicial' => '2026-10-15', 'datafinal' => '2026-10-15'))
              .to_return(body: { total: 0 }.to_json)
    provider.call_history(from: Time.zone.parse('2026-10-15T08:00:00-03:00'), to: Time.zone.parse('2026-10-15T18:00:00-03:00'), page: 2, extension: '1410')
    expect(request).to have_been_requested.once
  end

  ['/api/v1/dids', '/api/v1/admin/filas'].each do |path|
    it "treats an empty #{path} list as valid after verifying scope" do
      allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension').and_return('accountcode' => '8')
      allow(client).to receive(:request).with(:get, path).and_return([])
      expect(path.end_with?('dids') ? provider.dids : provider.queues).to eq([])
    end
  end

  it 'validates every page before reporting the extension registry as accessible' do
    path = '/api/v1/admin/ramais'
    first = { 'id' => 1, 'alias' => '1001', 'accountcode' => 8, 'secret' => 'discard-me' }
    page = { 'current_page' => 1, 'last_page' => 2, 'total' => 2, 'per_page' => 1, 'data' => [first] }
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension').and_return('filters' => { 'accountcode' => 8 })
    allow(client).to receive(:request).with(:get, path).and_return('ramais' => page, 'status' => {})
    second = page.merge('current_page' => 2, 'data' => [first.merge('id' => 2, 'alias' => '1002')])
    allow(client).to receive(:request).with(:get, "#{path}?page=2").and_return('ramais' => second)
    expect(provider.extensions).to eq([{ id: '1', name: '1001' }, { id: '2', name: '1002' }])
    second['data'].first['accountcode'] = 9
    expect { provider.extensions }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'blocks a recording without an explicitly configured provisional lookup' do
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension').and_return('accountcode' => '8')
    record = TelephonyCallRecord.new(account: integration.account, provider: 'pabx_v1', has_recording: true,
                                    external_tenant: '8', external_unique_id: 'synthetic-call-1')
    expect { provider.recording(record) }.to raise_error(Pabx::Error, 'RECORDING_MAPPING_PENDING')
  end
end
