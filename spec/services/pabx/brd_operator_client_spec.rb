# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdOperatorClient, :pabx do
  let(:integration) do
    create(:telephony_integration, pabx_username: 'tenant@example.test', pabx_password: SecureRandom.hex,
                                   pabx_settings: pabx_settings)
  end
  let(:client) { described_class.new(integration, code: '123456') }
  let(:account) { { 'id' => 20, 'email' => 'operator@example.test' } }
  let(:uri) { 'https://pbx.example.test/api/v1' }

  around do |example|
    with_modified_env('JRC_BRD_OPERATOR_EMAIL' => 'operator@example.test', 'JRC_BRD_OPERATOR_PASSWORD' => SecureRandom.hex,
                      'JRC_BRD_OPERATOR_ID' => '20', 'JRC_BRD_OPERATOR_URL' => 'https://pbx.example.test') { example.run }
  end

  before do
    allow(Resolv).to receive(:getaddresses).with('pbx.example.test').and_return(['93.184.216.34'])
    stub_request(:post, "#{uri}/auth/login").to_return { { body: { user: account, token: 'synthetic-only' }.to_json } }
  end

  it 'rejects an unverified or mismatched operator principal' do
    account['id'] = 21
    expect { client.with_verified_session { raise 'unexpected' } }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    expect { client.request(:get, '/api/v1/admin/users') }.to raise_error(Pabx::Error, 'FORBIDDEN')
  end

  it 'confirms only a pending enrollment on the verified operator session with a six-digit code' do
    operation = Pabx::BrdOperations.new('A005')
    expect { operation.prepare('code' => '1234') }.to raise_error(Pabx::Error)
    command = Pabx::BrdTransport.new(operation, 'code' => '000321')
    stub_request(:post, "#{uri}/auth/2fa/confirm").with(body: { code: '000321' }).to_return(body: '{"success":true}')
    expect(command.inspect).not_to include('000321')
    client.with_verified_session do
      expect { client.perform_operation(command) }.to raise_error(Pabx::Error, 'FORBIDDEN')
    end
    client.with_publication_session do
      expect(client.perform_operation(command)).to eq('success' => true)
      expect { client.perform_operation(command) }.to raise_error(Pabx::Error, 'FORBIDDEN')
    end
  end

  it 'uses an isolated identity and rejects tenant operations' do
    admin = Pabx::BrdTransport.new(Pabx::BrdOperations.new('A003'), {})
    tenant = Pabx::BrdTransport.new(Pabx::BrdOperations.new('C001'), {})
    stub_request(:get, "#{uri}/auth/2fa/status").with(headers: { 'Authorization' => 'Bearer synthetic-only' })
                                                .to_return(body: { enabled: true }.to_json)
    client.with_verified_session do
      expect { client.perform_operation(tenant) }.to raise_error(Pabx::Error, 'FORBIDDEN')
      expect(client.perform_operation(admin)).to eq('enabled' => true)
    end
    expect { client.perform_operation(admin) }.to raise_error(Pabx::Error, 'FORBIDDEN')
  end

  it 'keeps a client challenge out of the operator cache' do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    tenant = Pabx::Client.new(integration)
    expect { tenant.login_with_code!('000') }.to raise_error(Pabx::Error)
    tenant.login_with_code!('000123')
    expect { tenant.remember_verified_login! }.to raise_error(Pabx::Error, 'FORBIDDEN')
    tenant.with_verified_session { tenant.remember_verified_login! }
    expect(a_request(:post, "#{uri}/auth/login").with(body: hash_including('two_factor_code' => '000123'))).to have_been_made.once
  end
end
