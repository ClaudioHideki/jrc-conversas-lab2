# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pabx::BrdProjection do
  let(:mapping) { instance_double(Pabx::ScopeMapping, matches?: true) }
  let(:reader) { described_class.new(mapping) }

  it 'drops secrets in every layer and masks personal numbers' do
    keys = %w[secret md5secret password pass_web remotesecret two_factor_secret two_factor_recovery_codes remember_token pinCode]
    row = keys.index_with { 'never-disclose' }.merge('id' => 12, 'web' => 'S', 'numero' => '11999992345')
    result = reader.call('data' => [row], 'token' => 'never-disclose')
    expect(result).to eq(rows: [{ 'id' => '12', 'web' => 'S', 'numero' => '•••• 2345' }])
  end

  it 'checks tenant even in a non-projected object' do
    allow(mapping).to receive(:matches?).with(9).and_return(false)
    expect { reader.call('data' => [{ 'other' => { 'accountcode' => 9 } }]) }.to raise_error(Pabx::Error, 'TENANT_MISMATCH')
  end

  it 'rejects explicit errors instead of presenting empty success' do
    expect { reader.call('errors' => ['failed']) }.to raise_error(Pabx::Error, 'INVALID_RESPONSE')
  end
end
