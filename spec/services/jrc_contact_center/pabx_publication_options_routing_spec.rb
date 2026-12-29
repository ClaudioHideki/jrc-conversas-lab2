# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::PabxPublicationOptions do
  it 'keeps an imported shift distinct from the routing calendar with the same id' do
    rule = { 'times' => [{ 'id' => 23, 'name' => 'Calendar' }] }
    options = described_class.new(context: { account: double }, unit: double, origin: 'test', scope: {}, rule: rule, access: double)
    entry = instance_double(JrcContactCenter::PabxEntry, id: 23, external_id: '7', content: '{"name":"Shift"}', attributes: {})
    allow(options).to receive(:entries).with('hours').and_return(instance_double(ActiveRecord::Relation, find: entry))

    expect(options.option('hours', 23)).to include('external_id' => '7', 'name' => 'Shift')
    expect(options.option('hours', 23, routing: true)).to include('external_id' => '23', 'routing_catalog' => 'times')
    expect { options.option('hours', 24, routing: true) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
