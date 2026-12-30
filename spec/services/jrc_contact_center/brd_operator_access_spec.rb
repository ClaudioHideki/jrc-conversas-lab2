# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdOperatorAccess do
  let(:member) { instance_double(AccountUser, user_id: 23, id: 57, administrator?: true) }
  let(:integration) { instance_double(TelephonyIntegration) }
  let(:account) { instance_double(Account, id: 11, telephony_integration: integration) }
  let(:context) { { account: account, account_user: member, user: SuperAdmin.new } }
  let(:suite) { JrcContactCenter::BrdSuite.new(context: context) }
  let(:unit) { instance_double(JrcContactCenter::Unit, id: 15, name: 'Unidade fictícia', updated_at: Time.current) }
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
    units = instance_double(ActiveRecord::Relation, order: [unit])
    allow(suite).to receive_messages(authorize!: access, enabled?: true, prepare_source!: nil, active_units: units)
    allow(JrcContactCenter::PabxPublicationScope).to receive(:new).and_return(instance_double(JrcContactCenter::PabxPublicationScope, for_unit: rule))
    expect(suite.operator_overview).to be_nil
    expect(allowed?('A055')).to be(false)
  end

  it 'exposes a safe setup status without logging in when the service account is absent' do
    units = instance_double(ActiveRecord::Relation, order: [unit])
    scope = instance_double(JrcContactCenter::PabxPublicationScope, for_unit: rule)
    allow(suite).to receive_messages(authorize!: access, enabled?: true, prepare_source!: nil, active_units: units)
    allow(JrcContactCenter::PabxPublicationScope).to receive(:new).with(integration, 'operations').and_return(scope)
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

  context 'with an individual operator delegation' do
    let(:context) { { account: account, account_user: member, user: Object.new } }
    let(:member) { instance_double(AccountUser, user_id: 4, id: 61, administrator?: true) }
    let(:other) { instance_double(JrcContactCenter::Unit, id: 16, name: 'Outra unidade') }
    let(:directory) { instance_double(JrcContactCenter::PabxPublicationScope) }
    let(:units) { instance_double(ActiveRecord::Relation, order: [unit, other]) }

    before do
      rule.merge!('operators' => [4], 'operator_ids' => [4], 'operator_delegations' => { '4' => %w[A054 A055 A112] })
      allow(suite).to receive_messages(authorize!: access, enabled?: true, prepare_source!: nil, active_units: units)
      allow(JrcContactCenter::PabxPublicationScope).to receive(:new).with(integration, 'operations').and_return(directory)
      allow(directory).to receive(:for_unit).with(unit).and_return(rule)
      allow(directory).to receive(:for_unit).with(other).and_return(rule.except('operator_delegations'))
    end

    it 'limits an account administrator to their active unit and the intersection with its operation lists' do
      expect(Pabx::BrdOperatorClient).not_to receive(:new)
      expect(suite.operator_overview).to eq(units: [{ id: 15, name: unit.name }], reason: nil)
      expect(allowed?('A054')).to be(true)
      expect(allowed?('A055')).to be(true)
      expect(allowed?('A056')).to be(false)
      expect(allowed?('A112')).to be(false)
      rule['read_operations'] << 'A112'
      expect(allowed?('A112')).to be(true)
    end

    it 'shows the delegated card independently of the native settings link' do
      policy = Struct.new(:configure?, :administer?).new(true, true)
      allow(access).to receive_messages(policy: policy, account: account)
      allow(JrcContactCenter::BrdSuite).to receive(:new).with(context: context).and_return(suite)
      admin = JrcContactCenter::Administration.new(context: context, access: access)
      allow(admin).to receive_messages(queue_summary: {}, native_access_editor_available?: false, global_configuration?: true)
      navigation = { cards: [], native_links: { pabx_settings: false } }
      allow(admin).to receive(:navigation_payload) { navigation.deep_dup }
      payload = admin.desk_payload
      expect(payload[:cards]).to contain_exactly(key: 'operator', state: :available, count: nil)
      expect(payload.dig(:native_links, :pabx_settings)).to be(false)
      expect(payload.dig(:operator, :units).pluck(:id)).to eq([unit.id])
      policy[:administer?] = false
      expect(admin.desk_payload[:cards]).to be_empty
    end

    it 'reviews a delegated DID through the operator session without submitting or importing' do
      allow(suite).to receive_messages(authorize_current!: access, bind_unit: nil)
      allow(JrcContactCenter::AuthorityTransaction).to receive(:call).and_yield
      allow(JrcContactCenter::PabxPublication).to receive(:where).and_return(instance_double(ActiveRecord::Relation, order: []))
      inventory = instance_double(Pabx::BrdInventory)
      allow(Pabx::BrdInventory).to receive(:new).with(account).and_return(inventory)
      allow(inventory).to receive(:with_catalog).with(integration).and_yield(instance_double(Pabx::Client), mapping)
      operator = instance_double(Pabx::BrdOperatorClient)
      allow(Pabx::BrdOperatorClient).to receive(:new).with(integration, code: nil).and_return(operator)
      expect(operator).to receive(:with_publication_session).and_yield
      expect(operator).to receive(:perform_operation).once do |command|
        expect(command.operation.id).to eq('A054')
        expect(command.path).to eq('/api/v1/admin/alias/720')
        []
      end
      expect(JrcContactCenter::PabxEntry).not_to receive(:where)
      input = { 'alias' => '00002000001', 'obs' => 'Central', 'accountcode' => 720 }
      expect(suite.execute('A055', unit.id, input, nil)).to include(state: 'review', revision: be_present)
    end

    it 'binds the delegation to the configured account, integration, provider, tenant and unit coverage' do
      url = 'https://synthetic.example.test'
      allow(integration).to receive_messages(account_id: account.id, id: 53, pabx_settings: { 'base_url' => url })
      allow(JrcContactCenter::PabxPublicationScope).to receive(:new).and_call_original
      snapshot = { 'scope' => { 'issuer_company_id' => '65', 'business_unit_id' => nil } }
      allow(JrcContactCenter::ConfigurationAuditSnapshot).to receive(:capture).with(unit).and_return(snapshot)
      rule.merge!('issuer_company_id' => 65, 'business_unit_id' => nil)
      contract = { account_id: account.id, integration_id: 53, url: url, accountcode: '720', units: { unit.id.to_s => rule } }
      with_modified_env('JRC_BRD_PUBLISH_SCOPE' => contract.to_json) { expect(suite.operator_overview[:units].pluck(:id)).to eq([unit.id]) }
      { account_id: 99, integration_id: 54, url: 'https://other.example.test', accountcode: '721' }.each do |key, value|
        with_modified_env('JRC_BRD_PUBLISH_SCOPE' => contract.merge(key => value).to_json) { expect(suite.operator_overview).to be_nil }
      end
      rule['issuer_company_id'] = 66
      with_modified_env('JRC_BRD_PUBLISH_SCOPE' => contract.to_json) { expect(suite.operator_overview).to be_nil }
    end

    it 'does not inherit a grant from another user, a non-admin role or a different unit' do
      rule['operator_delegations'] = { '61' => %w[A054 A055] }
      expect(suite.operator_overview).to be_nil
      expect(allowed?('A054')).to be(false)
      rule['operator_delegations'] = { '4' => %w[A054 A055] }
      allow(member).to receive(:administrator?).and_return(false)
      expect(suite.operator_overview).to be_nil
      expect(allowed?('A055')).to be(false)
    end

    it 'fails closed on missing or malformed grants and keeps blocked endpoints unavailable' do
      [nil, true, '*', [], %w[C013], %w[A055 A004], %w[A999], { 'A054' => true }].each do |invalid|
        rule['operator_delegations']['4'] = invalid
        expect(suite.operator_overview).to be_nil
        expect(allowed?('A054')).to be(false)
      end
    end

    it 'requires both operator lists, the DID directory and explicit publication permission' do
      %w[operators operator_ids].each do |key|
        rule[key] = [5]
        expect(suite.operator_overview).to be_nil
        expect(allowed?('A055')).to be(false)
        rule[key] = [4]
      end
      rule['operator_delegations']['4'] = %w[A055]
      expect(allowed?('A055')).to be(false)
      rule['operator_delegations']['4'] << 'A054'
      allow(access.policy).to receive(:publish?).and_return(false)
      expect(allowed?('A054')).to be(true)
      expect(allowed?('A055')).to be(false)
    end

    it 'does not reveal setup to unrelated users or allow operations without the service identity' do
      allow(Pabx::BrdOperatorClient).to receive(:configured?).and_return(false)
      expect(suite.operator_overview).to eq(units: [], reason: 'IDENTITY')
      expect(allowed?('A054')).to be(false)
      rule.delete('operator_delegations')
      expect(suite.operator_overview).to be_nil
    end

    it 'requires read access to the same trunk before offering an edit' do
      rule['operator_delegations']['4'] << 'A115'
      rule['read_operations'] << 'A113'
      rule['write_operations'] << 'A115'
      rule['targets'].merge!('A113' => [11], 'A115' => [11, 12])
      expect(allowed?('A115')).to be(false)
      rule['operator_delegations']['4'] << 'A113'
      expect(allowed?('A115')).to be(true)
      expect(suite.send(:targets, Pabx::BrdOperations.new('A115'))).to eq(['11'])
      rule['targets']['A113'] = [13]
      expect(allowed?('A115')).to be(false)
    end

    it 'denies a revoked grant on confirmation before contacting either provider session' do
      allow(suite).to receive(:bind_unit)
      rule.delete('operator_delegations')
      expect(Pabx::BrdInventory).not_to receive(:new)
      expect(Pabx::BrdOperatorClient).not_to receive(:new)
      expect { suite.execute('A055', unit.id, {}, { 'revision' => 'old' }) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it 'checks grants again after a read or inside the publication lock' do
      suite.instance_variable_set(:@operation, Pabx::BrdOperations.new('A054'))
      allow(suite).to receive_messages(authorize_current!: access, bind_unit: nil)
      allow(directory).to receive(:for_unit).with(unit).and_return(rule.except('operator_delegations'))
      expect { suite.send(:current!, lock: true) }.to raise_error(Pundit::NotAuthorizedError)
    end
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
