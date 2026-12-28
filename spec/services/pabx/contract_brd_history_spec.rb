# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::Contract, :pabx do
  let(:integration) { create(:telephony_integration, pabx_settings: pabx_settings, pabx_username: 'fixture-user', pabx_password: 'fixture-only') }
  let(:contract) { described_class.new(Pabx::Settings.new(integration)) }
  let(:fields) do
    { 'unique_id' => 'uniqueid', 'tenant' => 'cliente_id', 'started_at' => 'calldate', 'direction' => 'direcao', 'status' => 'status',
      'inbound_extension' => 'destino', 'outbound_extension' => 'origem', 'duration_seconds' => 'tempo_total',
      'answered_seconds' => 'tempo_atendimento', 'recording_reference' => 'arquivo_audio', 'did' => 'did' }
  end
  let(:row) do
    { 'uniqueid' => 'example-1', 'cliente_id' => 92, 'direcao' => 'entrada', 'status' => 'Atendida', 'destino' => '1234',
      'calldate' => '2026-10-03 12:45:04', 'arquivo_audio' => '', 'tempo_total' => 35, 'tempo_atendimento' => 12,
      'ramais' => [{ 'password' => 'discard-me' }], 'ramal' => { 'secret' => 'discard-me' } }
  end

  before do
    mapping = Pabx::ScopeMapping.authorize(integration: integration, actor: create(:super_admin), accountcode: '8', cdr_identity: 'cliente_id:92')
    integration.pabx_settings = { 'expected_tenant' => '8', 'cdr_timezone' => 'America/Sao_Paulo',
                                  'scope_mapping' => mapping, 'cdr_fields' => fields }
  end

  it 'parses an explicit local time and keeps unconfirmed durations unknown' do
    page = contract.page('resultado' => { 'total' => 1, 'last_page' => 1, 'current_page' => 1, 'data' => [row] }, 'data' => { 'total' => 1 })
    expect(page[:rows].first).to include(direction: 'inbound', status: 'answered', extension: '1234', started_at: Time.utc(2026, 10, 3, 15, 45, 4),
                                         has_recording: false, duration_seconds: nil, answered_seconds: nil)
    expect(page.to_json).not_to include('discard-me')
  end

  it 'requires explicit customer authorization even when the value equals the tenant' do
    expect { contract.normalize(row.merge('cliente_id' => 8)) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    integration.pabx_settings.delete('scope_mapping')
    expect { contract.normalize(row.merge('cliente_id' => 8)) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'rejects missing zones, DST gaps, repeated times, missing participants and inconsistent totals' do
    integration.pabx_settings.delete('cdr_timezone')
    expect { contract.normalize(row) }.to raise_error(Pabx::Error, 'INVALID_TIME_ZONE')
    integration.pabx_settings['cdr_timezone'] = 'America/New_York'
    ['2026-03-08 02:30:00', '2026-11-01 01:30:00'].each do |time|
      expect { contract.normalize(row.merge('calldate' => time)) }.to raise_error(Pabx::Error, 'INVALID_CDR_TIME')
    end
    expect { contract.normalize(row.except('destino')) }.to raise_error(Pabx::Error, 'INVALID_EXTENSION')
    expect { contract.page('resultado' => { 'total' => 1 }, 'data' => { 'total' => 0 }) }.to raise_error(Pabx::Error)
  end

  it 'preserves distinct stable segment IDs and accepts only opt-in durations and safe recording references' do
    integration.pabx_settings['cdr_seconds_confirmed'] = true
    integration.pabx_settings['cdr_fields']['segment_id'] = 'part'
    first = contract.normalize(row.merge('part' => 1, 'arquivo_audio' => 'test-audio.wav'))
    expect(first).to include(duration_seconds: 35, answered_seconds: 12, has_recording: true)
    expect(contract.normalize(row.merge('part' => 1))[:external_unique_id]).to eq(first[:external_unique_id])
    expect(contract.normalize(row.merge('part' => 2))[:external_unique_id]).not_to eq(first[:external_unique_id])
  end

  it 'rejects an error or skipped page even with a zero count' do
    empty = { 'resultado' => { 'total' => 0, 'data' => [], 'current_page' => 2 } }
    expect { contract.page(empty) }.to raise_error(Pabx::Error, 'INVALID_PAGINATION')
    expect { contract.page(empty.merge('status' => 'failed')) }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
  end

  it 'rejects synchronization without a customer grant or a provider time zone' do
    settings = Pabx::Settings.new(integration)
    integration.pabx_settings.merge!('enabled' => true, 'sync_enabled' => true, 'base_url' => 'https://pbx.example.test')
    integration.pabx_settings.delete('cdr_timezone')
    expect { settings.validate! }.to raise_error(Pabx::Error, 'INVALID_TIME_ZONE')
    integration.pabx_settings.delete('scope_mapping')
    expect { settings.validate! }.to raise_error(Pabx::Error, 'INVALID_SCOPE_MAPPING')
  end

  it 'restricts spreadsheets to safe report columns' do
    export = Pabx::HistoryExport.new([{ extension: '=1+1', recording_reference: 'discard-me' }])
    expect(export.csv).to include("'=1+1")
    expect(export.csv).not_to include('discard-me')
    expect(export.xlsx).to start_with('PK')
  end
end
