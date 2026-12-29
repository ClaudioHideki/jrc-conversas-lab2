# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::PabxPublicationPlan do
  let(:rule) { { 'trunks' => [3], 'forward_numbers' => ['11999990001'] } }
  let(:options) { instance_double(JrcContactCenter::PabxPublicationOptions, rule: rule) }
  let(:input) do
    { 'extension' => '101', 'name' => 'Demo', 'area' => '11', 'trunk' => 3, 'bloqfixo' => '1',
      'bloqcel' => '1', 'bloqinterno' => '1', 'bloqintl' => '1', 'forward_when' => %w[O N], 'forward_after' => '25' }
  end

  def plan(mode, target)
    draft = input.merge('forwarding' => mode, 'forward_target' => target)
    described_class.new('extensions', options, draft).call
  end

  it 'uses the scoped technical number for forwarding rather than a local database key' do
    allow(options).to receive(:option).with('extensions', '2').and_return('name' => '102', 'external_id' => '98')
    allow(options).to receive(:technical_number).with('102').and_return('8102')
    value = plan('R', '2')
    expect(value['fields']).to include('sigame' => 'R', 'sigameto_ramal' => '8102', 'segsqdo' => 25)
    expect(value['links'].first['verified_technical']).to eq('8102')
  end

  it 'rejects a loop and uncommissioned external destinations' do
    allow(options).to receive(:option).with('extensions', '3').and_return('name' => '101', 'external_id' => '99')
    expect { plan('R', '3') }.to raise_error(JrcContactCenter::OperationError)
    expect { plan('E', '11999990002') }.to raise_error(JrcContactCenter::OperationError)
    expect(plan('E', '11999990001')['fields']['sigameto_exten']).to eq('11999990001')
    input.delete('forward_after')
    expect { plan('E', '11999990001') }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'keeps the queue order and rejects alphabetical replacement of the original sequence' do
    guard = Pabx::BrdQueueGuard.new('qId' => '500', 'selectto' => [1, 2, 3])
    expect { guard.validate!('qId' => '500', 'selectto' => [1, 3]) }.not_to raise_error
    expect { guard.validate!('qId' => '500', 'selectto' => [3, 1]) }.to raise_error(JrcContactCenter::OperationError)
  end
end
