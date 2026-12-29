# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdSuite do
  let(:member) { double(id: 8, user_id: 71) }
  let(:account) { double(id: 1) }
  let(:unit) { double(id: 15, updated_at: Time.current) }
  let(:client) { instance_double(Pabx::Client) }
  let(:mapping) { instance_double(Pabx::ScopeMapping) }
  let(:rule) { { 'operators' => [71], 'targets' => { 'C084' => [3] }, 'queues' => [8], 'trunks' => [2] } }
  let(:suite) { described_class.new(context: { account: account, account_user: member, user: double }) }
  let(:fields) { { 'id' => '3', 'web' => 'S', 'webrtc' => 'webrtc' } }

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
    expect(suite.send(:signature, review, { snapshot: 'first' }, double(id: 4))[:revision]).not_to eq(review['revision'])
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
