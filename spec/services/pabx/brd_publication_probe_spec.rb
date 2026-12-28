# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdPublicationProbe do
  let(:client) { instance_double(Pabx::Client) }
  let(:mapping) { instance_double(Pabx::ScopeMapping) }
  let(:plan) do
    { 'resource' => 'queues', 'links' => [], 'external_id' => '4', 'fields' => { 'selectto' => [9], 'qId' => '6001' } }
  end
  let(:member) { { 'queue_name' => '81', 'ramal' => { 'id' => 9 } } }
  let(:queue) { { 'id' => 4, 'name' => '81', 'qId' => '6001', 'accountcode' => 8, 'membros' => [member] } }

  before do
    allow(mapping).to receive(:matches?).with(8).and_return(true)
    dashboard = { 'status' => 'success', 'queues' => [queue] }
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-queue').and_return(dashboard)
    page = { 'current_page' => 1, 'last_page' => 1, 'total' => 1, 'per_page' => 50, 'data' => [queue] }
    allow(client).to receive(:request).with(:get, '/api/v1/admin/filas').and_return(page)
  end

  it 'uses the administrative number and blocks incomplete participant updates' do
    expect { described_class.new(client, mapping, plan).before }.not_to raise_error
    queue.delete('membros')
    expect { described_class.new(client, mapping, plan).before }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'does not reset a paused member or a penalty on an unrelated update' do
    member['paused'] = 1
    expect { described_class.new(client, mapping, plan).before }.to raise_error(JrcContactCenter::OperationError)
    member.replace('penalty' => 3, 'ramal' => { 'id' => 9 })
    expect { described_class.new(client, mapping, plan).before }.to raise_error(JrcContactCenter::OperationError)
  end
end
