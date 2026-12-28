# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdMenuGuard do
  subject(:guard) { described_class.new('1') }

  it 'allows shared submenus and terminal destinations' do
    graph = { '2' => [{ redirect: 'U', id: '3' }], '3' => [{ redirect: 'R', id: '1' }] }
    expect { guard.validate!(%w[2 3]) { |id| graph.fetch(id) } }.not_to raise_error
  end

  it 'rejects a path back to the proposed menu or a downstream cycle' do
    %w[1 2].each do |target|
      expect do
        described_class.new('1').validate!(['2']) { [{ redirect: 'U', id: target }] }
      end.to raise_error(JrcContactCenter::OperationError)
    end
  end

  it 'rejects an unverified destination' do
    expect do
      guard.validate!(['2']) { [{ redirect: 'U', id: '4', unconfirmed: true }] }
    end.to raise_error(JrcContactCenter::OperationError)
  end
end
