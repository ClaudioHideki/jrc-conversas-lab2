# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdLive, :pabx do
  let(:account) { create(:account) }
  let(:integration) do
    create(:telephony_integration, account: account, pabx_settings: pabx_settings.merge('technical_identity' => 'tenant_prefix'),
                                   pabx_username: 'fixture-user', pabx_password: 'fixture-only')
  end
  let(:client) { instance_double(Pabx::Client) }
  let(:states) { Array.new(48) { |i| ["8#{1000 + i}", i < 5 ? 'FREE' : 'UNREGISTERED'] }.to_h }
  let(:inventory) do
    Array.new(40) { |i| { 'id' => i + 1, 'accountcode' => 8, 'name' => "8#{1000 + i}", 'alias' => "Test #{i}", 'web' => i < 37 } }
  end
  let(:queues) do
    Array.new(10) do |i|
      code = "8#{i + 1}"
      members = inventory.slice(i * 2, 2).map { |row| { 'queue_name' => code, 'ramal' => row.merge('secret' => 'discard-me') } }
      { 'id' => i + 4, 'accountcode' => 8, 'name' => code, 'qId' => 6001 + i, 'membros' => members }
    end
  end

  def page(rows)
    { 'current_page' => 1, 'last_page' => 1, 'total' => rows.size, 'per_page' => 50, 'data' => rows }
  end

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with('JRC_BRD_READ_ACCOUNT_ID', '').and_return(account.id.to_s)
    allow(Pabx::Client).to receive(:new).and_return(client)
    allow(client).to receive(:with_verified_session).and_yield
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension')
                                      .and_return('filters' => { 'accountcode' => 8 }, 'status' => 'success', 'statusMap' => states)
    allow(client).to receive(:request).with(:get, '/api/v1/admin/ramais').and_return('ramais' => page(inventory), 'status' => {})
    allow(client).to receive(:request).with(:get, '/api/v1/admin/filas').and_return(page(queues))
    allow(client).to receive(:request).with(:post, '/api/v1/admin/dashboard-queue/search', anything, recording: false).and_return({})
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
  end

  it 'distinguishes inventory, web access, additional IDs and queue membership across cached reads' do
    snapshot = described_class.new(integration).call
    expect(snapshot[:agents].size).to eq(40)
    expect(snapshot[:agents].count { |row| row[:web] }).to eq(37)
    expect(snapshot[:agents].pluck(:state).tally).to eq('available' => 5, 'disconnected' => 35)
    expect(snapshot).to include(additional: 8, simultaneous: nil, waiting_calls: nil)
    expect(snapshot[:queues].first).to include(id: '4', name: '81', number: '6001')
    expect(snapshot[:queues].flat_map { |row| row[:members] }.size).to eq(20)
    expect(snapshot.to_json).not_to include('discard-me')
  end

  it 'reuses the validated snapshot across reads' do
    snapshot = described_class.new(integration).call
    expect(described_class.new(integration).call).to eq(snapshot)
    expect(client).to have_received(:request).with(:get, '/api/v1/admin/filas').once
  end

  it 'allows only explicit state groups and counts, without exposing call or channel details' do
    data = { 'accountcode' => 8, 'status' => 'success', 'extension_byState' => { 'RINGING' => ['81000'], 'BUSY' => 81_001 },
             'calls' => [{ 'accountcode' => 8, 'number' => 'discard-me' }], 'legs' => [], 'generatedAt' => '2026-12-01T01:02:03Z' }
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension').and_return(data)
    snapshot = described_class.new(integration).call
    expect(snapshot).to include(calls_count: 1, legs_count: 0, generated_at: '2026-12-01T01:02:03Z')
    expect(snapshot[:agents].take(2).pluck(:state)).to eq(%w[ringing unknown])
    expect(snapshot.to_json).not_to include('discard-me')
    data['calls'][0]['accountcode'] = 99
    expect { described_class.new(integration).read_snapshot }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'keeps two owners without assigning a single agent and preserves unknown states' do
    2.times do
      user = create(:user, account: account)
      create(:sip_credential, account: account, user: user, extension: '81000', enabled: true)
    end
    states.delete('81000')
    expect(described_class.new(integration).call[:agents].first).to include(links: 2, state: 'unknown', extension: '1000')
  end
end
