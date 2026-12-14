require 'rails_helper'

RSpec.describe JrcContactCenter::EndingActions::NicoDefinition do
  it 'selects only the existing native recording engine with no caller-controlled execution context' do
    expect(described_class.new.call('kind' => 'nico', 'parameters' => {})).to eq('kind' => 'nico', 'parameters' => {})
  end

  [nil, false, [], 'nico', {}, { 'kind' => 'crm', 'parameters' => {} }].each do |value|
    it "rejects an invalid Nico destination #{value.inspect}" do
      expect { described_class.new.call(value) }.to raise_error(JrcContactCenter::OperationError, 'invalid_ending_automation_definition')
    end
  end

  %w[account_id unit_id user_id recording_id call_id model provider prompt credentials].each do |field|
    it "does not accept #{field} from a rule as an execution authority or provider override" do
      input = { 'kind' => 'nico', 'parameters' => { field => 'SYNTHETIC forbidden override' } }
      expect { described_class.new.call(input) }.to raise_error(JrcContactCenter::OperationError, 'invalid_ending_automation_definition')
    end
  end
end
