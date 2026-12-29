# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdQuery do
  let(:mapping) { instance_double(Pabx::ScopeMapping, matches?: true) }
  let(:client) { instance_double(Pabx::Client) }
  let(:command) { Pabx::BrdTransport.new(Pabx::BrdOperations.new('C013'), {}) }
  let(:query) { described_class.new(client, mapping, command) }

  def page(number, id = number)
    { 'lista' => { 'current_page' => number, 'per_page' => 1, 'total' => 2, 'last_page' => 2,
                   'next_page_url' => 'https://ignored.invalid/', 'data' => [{ 'id' => id, 'secret' => 'hidden' }] } }
  end

  it 'never follows a URL returned in a response' do
    paths = []
    allow(client).to receive(:perform_operation) do |request|
      paths << request.path
      page(paths.length)
    end
    expect(query.call).to eq(rows: [{ 'id' => '1' }, { 'id' => '2' }])
    expect(paths).to eq([command.path, "#{command.path}?page=2"])
  end

  it 'rejects repeated ids, pages and changes of scope without partial results' do
    [page(2, 1), page(1), page(2).merge('accountcode' => 7)].each do |reply|
      allow(mapping).to receive(:matches?).with(7).and_return(false)
      allow(client).to receive(:perform_operation).and_return(page(1), reply)
      expect { query.call }.to raise_error(Pabx::Error)
    end
  end
end
