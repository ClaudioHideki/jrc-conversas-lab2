# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdSuite do
  let(:member) { instance_double(AccountUser, id: 8, user_id: 71) }
  let(:account) { instance_double(Account, id: 1) }
  let(:unit) { instance_double(JrcContactCenter::Unit, id: 15, updated_at: Time.current) }
  let(:client) { instance_double(Pabx::Client) }
  let(:mapping) { instance_double(Pabx::ScopeMapping) }
  let(:rule) { { 'operators' => [71], 'targets' => { 'C084' => [3] }, 'queues' => [8], 'trunks' => [2] } }
  let(:suite) { described_class.new(context: { account: account, account_user: member, user: double }) }
  let(:fields) { { 'id' => '3', 'web' => 'S', 'webrtc' => 'webrtc' } }

  def receipt(attributes)
    instance_double(JrcContactCenter::PabxPublication, attributes)
  end

  def select_action(id, values)
    operation = Pabx::BrdOperations.new(id)
    suite.instance_variable_set(:@operation, operation)
    suite.instance_variable_set(:@command, Pabx::BrdTransport.new(operation, values))
  end

  before do
    suite.instance_variable_set(:@rule, rule)
    suite.instance_variable_set(:@unit, unit)
    select_action('C084', fields)
  end

  it 'binds the revision to the operator, remote state, values, unit and preceding receipt' do
    review = suite.send(:signature, nil, { snapshot: 'first' }, nil).stringify_keys
    expect(suite.send(:signature, review, { snapshot: 'first' }, nil)[:revision]).to eq(review['revision'])
    expect(suite.send(:signature, review, { snapshot: 'second' }, nil)[:revision]).not_to eq(review['revision'])
    expect(suite.send(:signature, review, { snapshot: 'first' }, receipt(id: 4))[:revision]).not_to eq(review['revision'])
    select_action('C084', fields.merge('password' => 'changed-only'))
    expect(suite.send(:signature, review, { snapshot: 'first' }, nil)[:revision]).not_to eq(review['revision'])
    expect { suite.send(:signature, review.merge('expires' => 1), nil, nil) }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'only permits a configured destination and rejects unrelated resources' do
    expect { suite.send(:verify_targets!) }.not_to raise_error
    select_action('C084', fields.merge('id' => 9))
    expect { suite.send(:verify_targets!) }.to raise_error(Pundit::NotAuthorizedError)
    select_action('C029', 'queue' => [8, 9])
    expect { suite.send(:verify_targets!) }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'only keeps the public target and a bound fingerprint for verifiable changes' do
    plan = suite.send(:receipt_plan)
    expect(plan.keys.sort).to eq(%w[expected id operation_id])
    expect(plan['expected']).to eq(suite.send(:evidence, '3', fields.merge('name' => 'synthetic')))
    expect(plan['expected']).not_to eq(suite.send(:evidence, '4', fields))
    expect(plan['expected']).not_to eq(suite.send(:evidence, '3', fields.merge('web' => 'N')))
    expect(suite.send(:checkable?, receipt(state: 'uncertain'), plan, ['3'])).to be(true)
    expect(suite.send(:checkable?, receipt(state: 'accepted'), plan, ['9'])).to be(false)
    select_action('C084', fields.merge('password' => 'synthetic-test'))
    expect(suite.send(:receipt_plan)).to eq('operation_id' => 'C084')
  end

  it 'compares a pending receipt by GET without authorizing another submission' do
    plan = suite.send(:receipt_plan)
    inventory = instance_double(Pabx::BrdInventory)
    allow(account).to receive(:telephony_integration).and_return(:integration)
    allow(Pabx::BrdInventory).to receive(:new).with(account).and_return(inventory)
    allow(inventory).to receive(:with_catalog).with(:integration).and_yield(client, mapping)
    record = double
    allow(suite).to receive(:latest?).with(record).and_return(true)
    expect(client).to receive(:perform_operation).once do |query|
      expect(query.verb).to eq(:get)
      expect(query.path).to eq('/api/v1/admin/ramais/web/3')
      { 'data' => fields }
    end
    expect(suite.send(:compare_receipt, record, plan)).to be(true)
    allow(suite).to receive(:latest?).with(record).and_return(false)
    expect { suite.send(:compare_receipt, record, plan) }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'requires explicit authority for account-wide recording exports even on the list screen' do
    rule['read_operations'] = ['C106']
    operation = Pabx::BrdOperations.new('C106')
    expect(suite.send(:permitted?, operation, double)).to be(false)
    rule['recording_export_operators'] = [member.user_id]
    expect(suite.send(:permitted?, operation, double)).to be(true)
  end

  it 'never confirms a Web action without reading the same extension' do
    reply = { 'data' => fields.merge('password' => 'discard') }
    expect(client).to receive(:perform_operation).twice.and_return({ 'success' => true }, reply)
    expect(suite.send(:send_once, client, mapping)).to eq('confirmed')
  end

  it 'does not retry or report success after an ambiguous network failure' do
    expect(client).to receive(:perform_operation).once.and_raise(Pabx::Error, 'TIMEOUT')
    expect(suite.send(:send_once, client, mapping)).to eq('uncertain')
  end

  it 'rejects another tenant in a nested readback before accepting a command' do
    allow(mapping).to receive(:matches?).with(9).and_return(false)
    response = { 'data' => fields.merge('accountcode' => 9) }
    allow(client).to receive(:perform_operation).and_return(response)
    expect { suite.send(:observe, client, mapping) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end
end
