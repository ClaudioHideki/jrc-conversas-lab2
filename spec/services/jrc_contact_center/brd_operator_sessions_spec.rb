# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdOperatorSessions, :pabx do
  let(:integration) do
    create(:telephony_integration, pabx_username: 'tenant@example.test', pabx_password: SecureRandom.hex,
                                   pabx_settings: pabx_settings)
  end
  let(:member) { instance_double(AccountUser, user_id: 71, id: 51, administrator?: true) }
  let(:account) { instance_double(Account, id: integration.account_id, telephony_integration: integration) }
  let(:actor) { Struct.new(:id, :email).new(71, 'first@example.test') }
  let(:suite) do
    JrcContactCenter::BrdSuite.new(context: { account: account, account_user: member, user: actor }, browser_id: 'browser')
  end
  let(:unit) { instance_double(JrcContactCenter::Unit, id: 15, name: 'Synthetic') }
  let(:rule) do
    { 'operators' => [71, 72, 73, 74, 75], 'operator_ids' => [71, 72, 73, 74, 75],
      'operator_delegations' => (71..75).index_with { ['A054'] }.stringify_keys,
      'operator_identities' => { '71' => 121, '72' => 122, '73' => 123, '74' => 124 },
      'read_operations' => %w[A054 A112], 'targets' => { 'A054' => [8] } }
  end
  let(:store) { {} }
  let(:inventory) { instance_double(Pabx::BrdInventory) }
  let(:password) { SecureRandom.hex }
  let(:login) { suite.connect_operator(unit.id, password: password, code: '001234') }
  let(:identity) { { id: 121, email: actor.email } }
  let(:token) { SecureRandom.hex(24) }
  let(:query) { ->(handle) { suite.execute('A054', unit.id, { 'id' => '8' }, nil, operator_session: handle) } }

  def uri
    'https://pbx.example.test/api/v1'
  end

  before do
    allow(Redis::Alfred).to receive(:set).with(anything, '1', nx: true, ex: 10).and_return(true)
    allow(Redis::Alfred).to receive(:setex).with(anything, anything, 300) { |key, data| store[key] = data }
    allow(Redis::Alfred).to receive(:get) { |key| store[key] }
    allow(Redis::Alfred).to receive(:delete) { |key| store.delete(key) }
    allow(Resolv).to receive(:getaddresses).with('pbx.example.test').and_return(['93.184.216.34'])
    allow(Pabx::BrdInventory).to receive(:new).with(account).and_return(inventory)
    allow(inventory).to receive(:with_catalog).with(integration) { |_, &block| block.call(nil, Pabx::ScopeMapping.new(integration)) }
    access = instance_double(JrcContactCenter::AccessScope)
    allow(suite).to receive_messages(authorize!: access, enabled?: true, prepare_source!: nil, authorize_current!: access)
    allow(suite).to receive(:active_units).and_return(instance_double(ActiveRecord::Relation, order: [unit]))
    allow(suite).to receive(:bind_unit) { suite.instance_variable_set(:@unit, unit) }
    allow(JrcContactCenter::ModuleAccess).to receive(:blocked?).and_return(false)
    allow(JrcContactCenter::PabxPublicationScope).to receive(:new).and_return(instance_double(JrcContactCenter::PabxPublicationScope, for_unit: rule))
    allow(Pabx::BrdOperatorClient).to receive(:configured?).and_return(false)
    stub_request(:get, "#{uri}/auth/2fa/status").with(headers: { 'Authorization' => "Bearer #{token}" }).to_return(body: { enabled: true }.to_json)
    stub_request(:post, "#{uri}/auth/login").with(body: { email: actor.email, password: password, two_factor_code: '001234' })
                                            .to_return { { body: { user: identity, token: token }.to_json } }
  end

  it 'shows the individual card without the shared identity and never exposes credentials or upstream tokens' do
    expect(suite.operator_overview[:units]).to eq([{ id: 15, name: unit.name, individual: true }])
    expect(login).to include(unit_id: 15, expires_in: 300, operator_session: /\A[a-f0-9]{64}\z/)
    expect(login.to_json).not_to include(password, token, '001234', actor.email)
    expect(store.to_json).not_to include(token, password, login[:operator_session], actor.email)
  end

  it 'uses one personal login for two permitted reads, verifying the customer each time' do
    stub_request(:get, "#{uri}/admin/alias/8").with(headers: { 'Authorization' => "Bearer #{token}" }).to_return(body: '[]')
    2.times { expect(query.call(login[:operator_session])).to include(state: 'observed') }
    expect(inventory).to have_received(:with_catalog).exactly(3).times
    expect(a_request(:post, "#{uri}/auth/login")).to have_been_made.once
    suite.disconnect_operator(unit.id, login[:operator_session])
    expect(store).to be_empty
    expect { query.call(login[:operator_session]) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
  end

  it 'authenticates each of four different user pairs with independent handles and rejects reuse across units' do
    handles = (71..74).map do |id|
      actor.id = id
      actor.email = "synthetic-#{id}@example.test"
      bearer = SecureRandom.hex
      stub_request(:get, "#{uri}/auth/2fa/status").with(headers: { 'Authorization' => "Bearer #{bearer}" }).to_return(body: { enabled: true }.to_json)
      allow(member).to receive(:user_id).and_return(id)
      stub_request(:post, "#{uri}/auth/login").with(body: { email: actor.email, password: password, two_factor_code: '001234' })
                                              .to_return(body: { user: { id: id + 50, email: actor.email }, token: bearer }.to_json)
      suite.connect_operator(unit.id, password: password, code: '001234').fetch(:operator_session)
    end
    expect(handles.uniq.size).to eq(4)
    expect(store.size).to eq(4)
    allow(unit).to receive(:id).and_return(16)
    expect { query.call(handles.last) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
  end

  it 'keeps tenant dashboard checks on the customer bearer and the DID request on the operator bearer' do
    allow(Pabx::BrdInventory).to receive(:new).and_call_original
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    tenant = { email: integration.pabx_username, password: integration.pabx_password }
    stub_request(:post, "#{uri}/auth/login").with(body: tenant).to_return(body: { token: 'tenant-bearer' }.to_json)
    dashboard = stub_request(:get, "#{uri}/admin/dashboard-extension").with(headers: { 'Authorization' => 'Bearer tenant-bearer' })
    dashboard.to_return(body: { status: 'success', filters: { accountcode: 8 } }.to_json)
    stub_request(:get, "#{uri}/admin/alias/8").with(headers: { 'Authorization' => "Bearer #{token}" }).to_return(body: '[]')
    with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => account.id.to_s) do
      expect(query.call(login[:operator_session])).to include(state: 'observed')
    end
    expect(dashboard).to have_been_requested.twice
  end

  it 'denies an unmapped fifth administrator, even when service credentials exist' do
    allow(Pabx::BrdOperatorClient).to receive(:configured?).and_return(true)
    allow(member).to receive(:user_id).and_return(75)
    actor.id = 75
    expect(suite.operator_overview).to be_nil
    expect { login }.to raise_error(Pundit::NotAuthorizedError)
    expect(inventory).not_to have_received(:with_catalog)
  end

  it 'rejects malformed or shared mappings and limits even a super admin to explicitly delegated commands' do
    grant = JrcContactCenter::BrdOperatorGrant.new(member, rule, super_admin: true)
    expect(grant.allows?(Pabx::BrdOperations.new('A054'))).to be(true)
    expect(grant.allows?(Pabx::BrdOperations.new('A112'))).to be(false)
    [nil, [], { '71' => 0 }, { '71' => 121, '72' => 121 }].each do |invalid|
      rule['operator_identities'] = invalid
      expect(grant.listed?).to be(false)
    end
  end

  it 'refuses tenant credentials, another customer and missing or injected operator sessions' do
    expect { query.call(nil) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
    expect { suite.execute('A054', 15, { 'id' => '9' }, nil) }.to raise_error(Pundit::NotAuthorizedError)
    expect { suite.execute('A054', 15, { 'id' => '8' }, nil, operator_code: '123456') }.to raise_error(Pundit::NotAuthorizedError)
    actor.email = 'TENANT@example.test'
    expect { login }.to raise_error(Pundit::NotAuthorizedError)
    expect(inventory).not_to have_received(:with_catalog)
  end

  it 'refuses a stale grant even if the user still has a valid handle' do
    handle = login[:operator_session]
    rule['operator_delegations'].delete('71')
    expect { query.call(handle) }.to raise_error(Pundit::NotAuthorizedError)
    expect(inventory).to have_received(:with_catalog).once
  end

  it 'expires absolutely even if a stale ciphertext remains in the store' do
    handle = login[:operator_session]
    travel 301.seconds do
      expect { query.call(handle) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
    end
  end

  it 'rejects reuse by another administrator, another browser or after a scope change' do
    handle = login[:operator_session]
    suite.instance_variable_set(:@browser_id, 'other')
    expect { query.call(handle) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
    suite.instance_variable_set(:@browser_id, 'browser')
    rule['targets']['A054'] << 9
    expect { query.call(handle) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
    rule['targets']['A054'].pop
    allow(member).to receive(:user_id).and_return(72)
    actor.id = 72
    expect { query.call(handle) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED')
    expect(inventory).to have_received(:with_catalog).once
  end

  it 'invalidates a rejected bearer without replaying or attempting another login' do
    stub_request(:get, "#{uri}/admin/alias/8").to_return(status: 401)
    handle = login[:operator_session]
    2.times { expect { query.call(handle) }.to raise_error(Pabx::Error, 'OPERATOR_SESSION_EXPIRED') }
    expect(store).to be_empty
    expect(a_request(:post, "#{uri}/auth/login")).to have_been_made.once
    expect(a_request(:get, "#{uri}/admin/alias/8")).to have_been_made.once
  end

  it 'fails closed on disabled, missing or ambiguous factor status even when the credentials yielded a token' do
    [false, nil, 'true'].each do |flag|
      stub_request(:get, "#{uri}/auth/2fa/status").to_return(body: { enabled: flag }.to_json)
      expect { login }.to raise_error(Pabx::Error, 'OPERATOR_MFA_UNVERIFIED')
    end
    expect(store).to be_empty
  end

  it 'rejects an incomplete challenge even if a token is present' do
    reply = { token: token, user: identity, two_factor_required: true }
    stub_request(:post, "#{uri}/auth/login").to_return(body: reply.to_json)
    expect { login }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
    expect(store).to be_empty
  end

  it 'does not cache a rejected password or TOTP or return provider details' do
    stub_request(:post, "#{uri}/auth/login").to_return(status: 422, body: { details: password }.to_json)
    expect { login }.to raise_error(Pabx::Error, 'INVALID_REQUEST')
    expect(a_request(:get, "#{uri}/auth/2fa/status")).not_to have_been_made
    expect(store).to be_empty
  end

  it 'refuses a change of authorization during login' do
    allow(suite).to receive(:authorize_current!).and_raise(Pundit::NotAuthorizedError)
    expect { login }.to raise_error(Pundit::NotAuthorizedError)
    expect(store).to be_empty
  end

  it 'does not send a password if the customer dashboard is invalid or logins are throttled' do
    allow(inventory).to receive(:with_catalog).and_raise(Pabx::Error, 'TENANT_MISMATCH')
    expect { login }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    allow(Redis::Alfred).to receive(:set).and_return(nil)
    expect { login }.to raise_error(Pabx::Error, 'RATE_LIMITED')
    expect(a_request(:post, "#{uri}/auth/login")).not_to have_been_made
  end

  it 'requires six digits, a nonempty password and both the expected ID and email' do
    expect { suite.connect_operator(15, password: password, code: '123') }.to raise_error(Pabx::Error, 'INVALID_REQUEST')
    expect { suite.connect_operator(15, password: '', code: '001234') }.to raise_error(Pabx::Error, 'INVALID_REQUEST')
    identity[:id] = 122
    expect { login }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    identity.merge!(id: 121, email: 'other@example.test')
    expect { login }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
    expect(store).to be_empty
  end
end
