# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcVoiceQuality::CallProcessingReader do
  let(:reader) { described_class.new }
  let(:url) { 'https://quality.example.test/rest/v1/chamadas_pabx' }
  let(:query) { { select: 'account_id,call_id,status', account_id: 'eq.11', call_id: 'eq.same-call', limit: '2' } }

  around do |example|
    with_modified_env('SUPABASE_URL' => 'https://quality.example.test', 'SUPABASE_SERVICE_ROLE_KEY' => 'synthetic-only') { example.run }
  end

  %w[processando concluido erro].each do |state|
    it "reads only the exact authorized native #{state} state without changing the source" do
      request = stub_request(:get, url).with(query: query)
                                       .to_return(body: [{ account_id: 11, call_id: 'same-call', status: state }].to_json)
      expect(reader.call(account_id: 11, call_id: 'same-call')).to eq(state)
      expect(request).to have_been_requested.once
    end
  end

  it 'keeps absent and unknown legacy states unknown rather than inventing a queued analysis' do
    [[], [{ account_id: 11, call_id: 'same-call', status: nil }],
     [{ account_id: 11, call_id: 'same-call', status: 'SYNTHETIC-legacy-state' }]].each do |rows|
      stub_request(:get, url).with(query: query).to_return(body: rows.to_json)
      expect(reader.call(account_id: 11, call_id: 'same-call')).to be_nil
    end
  end

  it 'rejects foreign, missing-account and wrong-call rows despite transport success' do
    [{ account_id: 22, call_id: 'same-call', status: 'erro' },
     { call_id: 'same-call', status: 'erro' }, { account_id: 11, call_id: 'another-call', status: 'erro' }].each do |row|
      stub_request(:get, url).with(query: query).to_return(body: [row].to_json)
      expect { reader.call(account_id: 11, call_id: 'same-call') }.to raise_error(JrcVoiceQuality::PersistenceError)
    end
  end

  it 'rejects ambiguous duplicate states instead of silently choosing a row' do
    row = { account_id: 11, call_id: 'same-call', status: 'processando' }
    stub_request(:get, url).with(query: query).to_return(body: [row, row].to_json)
    expect { reader.call(account_id: 11, call_id: 'same-call') }.to raise_error(JrcVoiceQuality::PersistenceError)
  end

  it 'rejects malformed bodies, missing status, extra provider data and non-string states' do
    [nil, {}, [{}], [{ account_id: 11, call_id: 'same-call' }],
     [{ account_id: 11, call_id: 'same-call', status: false }],
     [{ account_id: 11, call_id: 'same-call', status: 'erro', error_detail: 'SYNTHETIC private detail' }]].each do |rows|
      stub_request(:get, url).with(query: query).to_return(body: rows.to_json)
      expect { reader.call(account_id: 11, call_id: 'same-call') }.to raise_error(JrcVoiceQuality::PersistenceError)
    end
  end

  it 'requires configuration and safe scoped identifiers before any transport request' do
    with_modified_env('SUPABASE_SERVICE_ROLE_KEY' => '') do
      expect { reader.call(account_id: 11, call_id: 'same-call') }.to raise_error(JrcVoiceQuality::ConfigurationError)
    end
    expect { reader.call(account_id: 0, call_id: 'same-call') }.to raise_error(JrcVoiceQuality::PersistenceError)
    expect { reader.call(account_id: 11, call_id: 'same-call),account_id.eq.22') }.to raise_error(JrcVoiceQuality::PersistenceError)
  end
end
