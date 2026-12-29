# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdExtensionGuard do
  let(:original) do
    { 'sigame' => 'R', 'fw_qdo' => %w[O N], 'segsqdo' => 20, 'sigameto_ramal' => '81005',
      'identify' => '1199998888', 'gravacao' => 'Y', 'secret' => 'never-export', 'pass_web' => 'never-export' }
  end

  it 'retains only safe fields on a rename and respects explicit options' do
    retained = described_class.new(original).retained('alias_name' => 'Novo', 'gravacao' => 'N')
    expect(retained).to eq(original.except('secret', 'pass_web', 'gravacao'))
  end

  it 'refuses unknown, incomplete and credential-dependent forwarding instead of clearing it' do
    [{}, original.except('fw_qdo'), original.except('segsqdo'), { 'sigame' => 'C' }].each do |row|
      expect { described_class.new(row).retained({}) }.to raise_error(JrcContactCenter::OperationError)
    end
  end

  it 'rejects arbitrary fields and accepts an explicitly disabled route' do
    expect { described_class.options('pass' => 'no') }.to raise_error(Pabx::Error)
    expect(described_class.new('sigame' => 0).retained({})).to eq('sigame' => '0')
  end
end
