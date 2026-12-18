# frozen_string_literal: true

require 'rails_helper'

# Stored grammar only. These cases do not prove dispatch, inbox delivery,
# recipient authority, database concurrency or any external channel.
RSpec.describe JrcContactCenter::EndingActions::RuleDefinition do
  let(:validator) { described_class.new }
  let(:rule) do
    {
      'code' => 'SYNTHETIC_NOTICE', 'name' => 'SYNTHETIC owner notice', 'reason_code' => 'SYNTHETIC_REASON',
      'queue_id' => '51', 'timing' => 'call_end', 'active' => false, 'destination_schema_version' => 2,
      'execution_mode' => 'agent_confirmation', 'conditions' => { 'outcome_codes' => [] },
      'scope' => { 'queue_scope_version_id' => '31', 'integrity_sha256' => 'a' * 64,
                   'unit_id' => '21', 'issuer_company_id' => nil, 'business_unit_id' => nil },
      'actions' => [{ 'kind' => 'project_task', 'parameters' => {
        'project_id' => '11', 'due_after_days' => nil,
        'attributes' => { 'title' => 'SYNTHETIC native target', 'priority' => 'medium',
                          'estimated_minutes' => 0, 'board_column_id' => '12' }
      } }]
    }
  end
  let(:document) { { 'version' => 1, 'entries' => [rule] } }

  it 'keeps an absent new option absent in a historical schema without reinterpreting its JSON' do
    rule.delete('destination_schema_version')
    before = JSON.generate(document)
    expect(validator.call(document)).to eq(document)
    expect(JSON.generate(document)).to eq(before)
    expect(rule).not_to have_key('notify_owner')
  end

  it 'does not enable notifications merely because a new destination schema is present' do
    before = JSON.generate(document)
    expect(validator.call(document)).to eq(document)
    expect(JSON.generate(document)).to eq(before)
    expect(rule).not_to have_key('notify_owner')
  end

  [true, false].each do |enabled|
    it "retains an explicitly configured native-owner notification #{enabled.inspect}" do
      rule['notify_owner'] = enabled
      before = JSON.generate(document)
      expect(validator.call(document)).to eq(document)
      expect(JSON.generate(document)).to eq(before)
      expect(rule.fetch('notify_owner')).to be(enabled)
      expect(rule.fetch('active')).to be(false)
    end
  end

  [nil, 'true', 'false', 0, 1, [], {}].each do |invalid|
    it "rejects malformed notification option #{invalid.inspect} without coercing a grant" do
      rule['notify_owner'] = invalid
      expect { validator.call(document) }.to raise_error(JrcContactCenter::OperationError, 'invalid_ending_automation_definition')
    end
  end

  [true, false].each do |enabled|
    it "rejects notification option #{enabled.inspect} on an implicit historical schema" do
      rule.delete('destination_schema_version')
      rule['notify_owner'] = enabled
      expect { validator.call(document) }.to raise_error(JrcContactCenter::OperationError, 'invalid_ending_automation_definition')
    end
  end
end
