# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdOperatorAccess do
  let(:member) { instance_double(AccountUser, user_id: 23, id: 57, administrator?: true) }
  let(:integration) { instance_double(TelephonyIntegration) }
  let(:account) { instance_double(Account, id: 11, telephony_integration: integration) }
  let(:context) { { account: account, account_user: member, user: SuperAdmin.new } }
  let(:suite) { JrcContactCenter::BrdSuite.new(context: context) }
  let(:unit) { instance_double(JrcContactCenter::Unit, id: 15, name: 'Unidade fictícia') }
  let(:access) { instance_double(JrcContactCenter::AccessScope, policy: Struct.new(:publish?).new(true)) }

  let(:rule) do
    { 'operators' => [23], 'operator_ids' => [23], 'resources' => %w[operations numbers],
      'read_operations' => %w[A054 A047], 'write_operations' => %w[A055 A056 A050],
      'targets' => { 'A054' => [720, 721], 'A056' => [3911], 'A050' => [27] } }
  end

  def mapping
    @mapping ||= instance_double(Pabx::ScopeMapping, accountcode: '720')
  end

  before do
    allow(Pabx::ScopeMapping).to receive(:new).with(integration).and_return(mapping)
    allow(mapping).to receive(:matches?) { |value| value.to_s == '720' }
    allow(Pabx::BrdOperatorClient).to receive(:configured?).with(integration).and_return(true)
    allow(JrcContactCenter::ModuleAccess).to receive(:blocked?).and_return(false)
    suite.instance_variable_set(:@rule, rule)
    suite.instance_variable_set(:@unit, unit)
  end

  def allowed?(code)
    suite.send(:permitted?, Pabx::BrdOperations.new(code), access)
  end

  it 'never advertises the operator workspace to an ordinary administrator' do
    allow(member).to receive(:administrator?).and_return(false)
    expect(allowed?('A055')).to be(false)
    allow(member).to receive(:administrator?).and_return(true)
    context[:user] = Object.new
    expect(suite.operator_overview).to be_nil
    expect(allowed?('A055')).to be(false)
  end

  it 'exposes a safe setup status without logging in when the service account is absent' do
    allow(suite).to receive_messages(authorize!: access, enabled?: true, prepare_source!: nil)
    allow(Pabx::BrdOperatorClient).to receive(:configured?).and_return(false)
    expect(Pabx::BrdOperatorClient).not_to receive(:new)
    expect(suite.operator_overview).to eq(units: [], reason: 'IDENTITY')
    expect(allowed?('A055')).to be(false)
  end

  it 'requires both unit lists, active scope and a grant to advertise a unit' do
    units = instance_double(ActiveRecord::Relation, order: [unit])
    allow(suite).to receive_messages(authorize!: access, enabled?: true, prepare_source!: nil, active_units: units)
    scope = instance_double(JrcContactCenter::PabxPublicationScope, for_unit: rule)
    allow(JrcContactCenter::PabxPublicationScope).to receive(:new).with(integration, 'operations').and_return(scope)
    expect(suite.operator_overview[:units]).to eq([{ id: 15, name: 'Unidade fictícia' }])
    rule['operators'] = []
    expect(suite.operator_overview).to eq(units: [], reason: 'SCOPE')
    rule['operators'] = [23]
    rule['operator_ids'] = [24]
    expect(suite.operator_overview[:units]).to be_empty
    expect(allowed?('A055')).to be(false)
  end

  it 'uses separate customer and DID targets and refuses an invented customer even in the list' do
    expect(allowed?('A055')).to be(true)
    expect(suite.send(:targets, Pabx::BrdOperations.new('A054'))).to eq(['720'])
    suite.instance_variable_set(:@operation, Pabx::BrdOperations.new('A054'))
    expect { suite.send(:prepare_command, { 'id' => 721 }) }.to raise_error(Pundit::NotAuthorizedError)
    rule['targets']['A054'] = [3911]
    expect(allowed?('A056')).to be(false)
    expect(allowed?('A055')).to be(false)
  end

  it 'does not enable changes without the corresponding directory and publish permission' do
    expect(allowed?('A050')).to be(true)
    rule['read_operations'].delete('A047')
    expect(allowed?('A050')).to be(false)
    allow(access.policy).to receive(:publish?).and_return(false)
    expect(allowed?('A055')).to be(false)
    expect(allowed?('A054')).to be(true)
  end

  it 'never promotes blocked administrative endpoints through the unit rule' do
    blocked = Pabx::BrdOperations::CATALOG.keys.grep(/\AA/).reject { |id| Pabx::BrdOperations.new(id).direct? }
    expect(blocked.size).to eq(9)
    rule['write_operations'].concat(blocked)
    rule['read_operations'].concat(blocked)
    blocked.each { |id| expect(allowed?(id)).to be(false) }
  end

  describe 'A055' do
    let(:input) { { 'alias' => '00002000001', 'obs' => 'Central', 'accountcode' => 720 } }
    let(:operator) { instance_double(Pabx::BrdOperatorClient) }
    let(:customer) { instance_double(Pabx::Client) }
    let(:entries) { instance_double(ActiveRecord::Relation, exists?: false, find_each: [].each) }
    let(:record) { instance_double(JrcContactCenter::PabxPublication, id: 44, state: 'confirmed') }
    let(:row) { { 'id' => 3911, 'did' => input['alias'], 'accountcode' => 720, 'secret' => 'never-store-me' } }

    before do
      suite.instance_variable_set(:@operation, Pabx::BrdOperations.new('A055'))
      suite.send(:prepare_command, input)
      allow(Pabx::BrdOperatorClient).to receive(:new).with(integration, code: nil).and_return(operator)
      allow(operator).to receive(:with_publication_session).and_yield
      inventory = instance_double(Pabx::BrdInventory)
      allow(Pabx::BrdInventory).to receive(:new).with(account).and_return(inventory)
      allow(inventory).to receive(:with_catalog).with(integration).and_yield(customer, mapping)
      allow(suite).to receive(:reserve_request).and_return(record)
      allow(suite).to receive(:current!).with(lock: true)
      allow(JrcContactCenter::AuthorityTransaction).to receive(:call).and_yield
      allow(JrcContactCenter::PabxEntry).to receive(:where).with(account: account, origin: nil, resource: 'numbers').and_return(entries)
    end

    def expect_creation
      expect(operator).to receive(:perform_operation).exactly(3).times.and_return([], { 'id' => 3911 }, [input.merge('id' => 3911)])
      expect(record).to receive(:update!).with(state: 'confirmed')
      expect(customer).to receive(:request).with(:get, '/api/v1/dids').and_return([row])
    end

    it 'rejects malformed numbers and foreign account codes before an operator request' do
      expect { suite.send(:prepare_command, input.merge('alias' => 'SIP/test')) }.to raise_error(Pabx::Error)
      expect { suite.send(:prepare_command, input.merge('accountcode' => 721)) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it 'uses the verified operator session to prepare a review without sending or importing' do
      expect(operator).to receive(:perform_operation).once do |command|
        expect(command.path).to eq('/api/v1/admin/alias/720')
        []
      end
      allow(suite).to receive(:reserve_request).and_return(state: 'review')
      expect(customer).not_to receive(:request)
      expect(entries).not_to receive(:create!)
      expect(suite.send(:write, nil)).to eq(state: 'review')
    end

    it 'creates a unit entry only after two independent readbacks and reauthorization' do
      expect_creation
      expect(entries).to receive(:create!) do |attributes|
        expect(attributes.slice(:unit, :external_id)).to eq(unit: unit, external_id: '3911')
        data = JSON.parse(attributes[:content])
        expect(data['did']).to eq(input['alias'])
        expect(data).not_to have_key('secret')
      end
      expect(suite.send(:write, {})).to include(state: 'confirmed', imported: true)
      expect(suite).to have_received(:current!).with(lock: true)
    end

    it 'does not replace an existing unit entry or send a second creation' do
      expect_creation
      allow(entries).to receive(:exists?).with(external_id: '3911').and_return(true)
      expect(entries).not_to receive(:create!)
      expect(suite.send(:write, {})).to include(state: 'confirmed', imported: false)
    end

    it 'keeps the confirmed receipt if customer verification expires after the write' do
      expect(operator).to receive(:perform_operation).exactly(3).times.and_return([], { 'id' => 3911 }, [input.merge('id' => 3911)])
      expect(record).to receive(:update!).with(state: 'confirmed')
      allow(customer).to receive(:request).and_raise(Pabx::Error, 'INVALID_CREDENTIALS')
      expect(entries).not_to receive(:create!)
      expect(suite.send(:write, {})).to include(state: 'confirmed', imported: false, receipt_id: 44)
    end

    it 'skips an alias already imported under another ID' do
      expect_creation
      allow(entries).to receive(:find_each).and_return([Struct.new(:content).new(row.to_json)].each)
      expect(entries).not_to receive(:create!)
      expect(suite.send(:write, {})).to include(state: 'confirmed', imported: false)
    end

    it 'distinguishes provider success from a mismatched tenant' do
      row['accountcode'] = 721
      expect_creation
      expect(entries).not_to receive(:create!)
      expect(suite.send(:write, {})).to include(state: 'confirmed', imported: false)
    end

    it 'keeps the external receipt if the local authorization changes before the lock' do
      expect_creation
      allow(suite).to receive(:current!).and_raise(Pundit::NotAuthorizedError)
      expect(entries).not_to receive(:create!)
      expect(suite.send(:write, {})).to include(state: 'confirmed', imported: false)
    end
  end
end
