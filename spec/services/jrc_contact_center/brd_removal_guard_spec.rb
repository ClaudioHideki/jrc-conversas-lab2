# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::BrdRemovalGuard do
  let(:account) { double }
  let(:guard) { described_class.new(account, 'origin') }
  let(:entries) { instance_double(ActiveRecord::Relation) }
  let(:item) do
    content = { 'audio_id' => 10, 'options' => [{ 'redirect' => 'H', 'id' => '9' }] }
    instance_double(JrcContactCenter::PabxEntry, content: content.to_json)
  end

  before do
    allow(JrcContactCenter::PabxEntry).to receive(:where).with(account: account, origin: 'origin').and_return(entries)
    allow(entries).to receive(:exists?).and_return(false)
    allow(entries).to receive(:where).with(resource: %w[numbers ivr]).and_return(entries)
    allow(entries).to receive(:find_each).and_yield(item)
  end

  it 'refuses to break a local greeting, calendar, DID or linked queue' do
    allow(JrcContactCenter::Queue).to receive(:exists?).with(account: account, external_ref: 'brd:queue:12').and_return(true)
    expect { guard.check!('C041', '12') }.to raise_error(JrcContactCenter::OperationError)
    expect { guard.check!('C009', '10') }.to raise_error(JrcContactCenter::OperationError)
    expect { guard.check!('C092', '9') }.to raise_error(JrcContactCenter::OperationError)
    allow(item).to receive(:content).and_return({ 'route_code' => 'P', 'route_ref' => '10' }.to_json)
    expect { guard.check!('C047', '10') }.to raise_error(JrcContactCenter::OperationError)
    expect { guard.check!('C009', '11') }.not_to raise_error
  end
end
