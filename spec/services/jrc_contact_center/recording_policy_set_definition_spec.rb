# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::RecordingPolicySetDefinition do
  let(:unit) { JrcContactCenter::Unit.new(id: 7, account_id: 5, settings: {}) }
  let(:criteria) { JrcContactCenter::RecordingPolicyCriteria::CATEGORIES.index_with { [] } }
  let(:policy) do
    { 'id' => '11111111-1111-4111-8111-111111111111', 'name' => 'SYNTHETIC reviewed policy',
      'priority' => 0, 'active' => true, 'mode' => 'on_demand', 'criteria' => criteria,
      'whole_unit_confirmed' => true, 'notice' => 'SYNTHETIC private notice', 'retention_days' => nil }
  end
  let(:input) { { 'schema_version' => 3, 'policies' => [policy] } }
  let(:definition) { JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input) }
  let(:context) { criteria.merge('unit_id' => unit.id.to_s) }

  it 'uses the existing unit parser and requires explicit priority, mode and consent without operational defaults' do
    parsed = described_class.parse(input)
    expect(parsed).to include('schema_version' => 3)
    expect(parsed.fetch('policies').sole).to include('priority' => 0, 'mode' => 'on_demand', 'retention_days' => nil)
    expect(definition.fetch('scope_snapshot')).to include('unit_id' => '7', 'account_id' => '5')
  end

  [nil, false, 0, [], 'policy'].each do |value|
    it "rejects a malformed policy entry #{value.inspect} instead of discarding it" do
      expect { described_class.parse(input.merge('policies' => [value])) }
        .to raise_error(JrcContactCenter::OperationError, described_class::ERROR)
    end
  end

  [nil, false, '0', 1.0, 9_007_199_254_740_992].each do |value|
    it "rejects an ambiguous or unsafe priority #{value.inspect}" do
      expect { described_class.parse(input.merge('policies' => [policy.merge('priority' => value)])) }
        .to raise_error(JrcContactCenter::OperationError, described_class::ERROR)
    end
  end

  it 'rejects a float schema version and unknown actor or scope overrides' do
    expect { described_class.parse(input.merge('schema_version' => 3.0)) }.to raise_error(JrcContactCenter::OperationError)
    expect { described_class.parse(input.merge('account_id' => 8)) }.to raise_error(JrcContactCenter::OperationError)
    expect { described_class.parse(input.merge('policies' => [policy.merge('actor_id' => 8)])) }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'requires fresh explicit whole-unit consent even for a local draft without extra criteria' do
    expect { described_class.parse(input.merge('policies' => [policy.merge('whole_unit_confirmed' => false)])) }
      .to raise_error(JrcContactCenter::OperationError, 'recording_policy_unit_confirmation_required')
  end

  it 'does not mistake a team criterion for a whole-unit rule' do
    selected = policy.merge('criteria' => criteria.merge('team_ids' => ['12']), 'whole_unit_confirmed' => false)
    expect(described_class.parse(input.merge('policies' => [selected])).fetch('policies').sole)
      .to include('whole_unit_confirmed' => false, 'criteria' => criteria.merge('team_ids' => ['12']))
    expect { described_class.parse(input.merge('policies' => [selected.merge('whole_unit_confirmed' => true)])) }
      .to raise_error(JrcContactCenter::OperationError)
  end

  it 'rejects duplicate logical identities after case normalization' do
    duplicate = policy.merge('id' => policy.fetch('id').upcase)
    expect { described_class.parse(input.merge('policies' => [policy, duplicate])) }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'rejects duplicate reference values and non-string opaque provider identifiers' do
    duplicate = criteria.merge('queue_ids' => ['12', 12])
    expect { described_class.parse(input.merge('policies' => [policy.merge('criteria' => duplicate, 'whole_unit_confirmed' => false)])) }
      .to raise_error(JrcContactCenter::OperationError)
    expect { JrcContactCenter::RecordingPolicyCriteria.parse(criteria.merge('ivr_ids' => [false])) }
      .to raise_error(JrcContactCenter::OperationError)
  end

  it 'keeps notices out of the native audit snapshot while retaining policy priorities and their hashes' do
    snapshot = JrcContactCenter::RecordingPolicyDraft.audit_snapshot(definition)
    expect(snapshot.to_json).not_to include(policy.fetch('notice'))
    expect(snapshot.fetch('policies').sole).to include(
      'priority' => 0, 'notice_present' => true, 'notice_sha256' => Digest::SHA256.hexdigest(policy.fetch('notice'))
    )
  end

  it 'retains schema-three identity only with an exact canonical unit snapshot and reference digest' do
    stored = definition.merge('criteria_revision' => 'a' * 64)
    unit.settings = { JrcContactCenter::RecordingPolicyDraft::KEY => stored }
    expect(JrcContactCenter::RecordingPolicyDraft.stored(unit)).to eq(stored)
    unit.settings = { JrcContactCenter::RecordingPolicyDraft::KEY => stored.merge('criteria_revision' => false) }
    expect { JrcContactCenter::RecordingPolicyDraft.stored(unit) }.to raise_error(JrcContactCenter::OperationError)
  end

  it 'fails closed when the legacy authorization helper is called for a set without the current native actor context' do
    expect { JrcContactCenter::RecordingPolicyDraft.authorize_queues!(unit: unit, definition: definition, scope: JrcContactCenter::Queue.none) }
      .to raise_error(Pundit::NotAuthorizedError)
  end

  describe 'unit-bounded native priority resolution' do
    it 'uses the lowest numeric priority including negative and zero values, without combining two policies' do
      lower = policy.merge('id' => '22222222-2222-4222-8222-222222222222', 'priority' => -1, 'mode' => 'automatic', 'retention_days' => 21)
      candidate = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.merge('policies' => [policy, lower]))
      selected = JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: candidate).call(context)
      expect(selected).to include('selected_policy_id' => lower.fetch('id'), 'priority' => -1, 'mode' => 'automatic',
                                  'retention_days' => 21, 'applied' => false, 'provider_state' => 'not_verified')
      expect(selected.fetch('matching_policy_ids')).to eq([lower.fetch('id'), policy.fetch('id')])
    end

    it 'rejects a tied winning priority rather than choosing by ID or array order' do
      tied = policy.merge('id' => '22222222-2222-4222-8222-222222222222')
      candidate = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.merge('policies' => [tied, policy]))
      expect { JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: candidate).call(context) }
        .to raise_error(JrcContactCenter::OperationError, 'recording_policy_priority_conflict')
    end

    it 'does not select an inactive policy or fabricate a provider success for no local match' do
      inactive = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.merge('policies' => [policy.merge('active' => false)]))
      result = JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: inactive).call(context)
      expect(result).to include('selected_policy_id' => nil, 'matching_policy_ids' => [], 'priority' => nil, 'applied' => false)
    end

    it 'uses OR inside a category and AND between all five populated categories with explicit synthetic opaque references' do
      selected = criteria.merge('queue_ids' => %w[11 12], 'team_ids' => ['17'],
                                'ivr_ids' => ['SYNTHETIC-URA'], 'extension_ids' => ['SYNTHETIC-RAMAL'], 'call_types' => ['SYNTHETIC-TYPE'])
      row = policy.merge('criteria' => selected, 'whole_unit_confirmed' => false)
      candidate = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.merge('policies' => [row]))
      subject = JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: candidate)
      matching = selected.merge('queue_ids' => ['12'], 'unit_id' => '7')
      expect(subject.call(matching).fetch('selected_policy_id')).to eq(policy.fetch('id'))
      selected.each_key do |category|
        expect(subject.call(matching.merge(category => ['SYNTHETIC-DIFFERENT'])).fetch('selected_policy_id')).to be_nil
      end
    end

    it 'always enforces the native unit boundary even for an unconstrained policy' do
      selector = JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: definition)
      expect { selector.call(context.merge('unit_id' => '8')) }
        .to raise_error(JrcContactCenter::OperationError, 'invalid_recording_policy_context')
    end
  end

  describe 'explicit Cadastro Mestre client criteria without rewriting schema three' do
    let(:client_criteria) { criteria.merge('company_ids' => %w[41 42]) }
    let(:client_policy) { policy.merge('criteria' => client_criteria, 'whole_unit_confirmed' => false) }
    let(:client_input) { { 'schema_version' => 4, 'policies' => [client_policy] } }
    let(:client_definition) { JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: client_input) }

    it 'keeps the historical schema-three document byte-equivalent and requires explicit schema-four categories' do
      original = definition.merge('criteria_revision' => 'a' * 64)
      unit.settings = { JrcContactCenter::RecordingPolicyDraft::KEY => original.deep_dup }
      expect(JrcContactCenter::RecordingPolicyDraft.stored(unit).to_json).to eq(original.to_json)
      expect(described_class.parse(client_input).fetch('policies').sole.fetch('criteria')).to eq(client_criteria)
      expect { described_class.parse(input.merge('policies' => [client_policy])) }.to raise_error(JrcContactCenter::OperationError)
      expect { described_class.parse(client_input.merge('policies' => [policy])) }.to raise_error(JrcContactCenter::OperationError)
    end

    it 'treats client-only selection as restricted and never asks for or supplies whole-unit consent' do
      expect(described_class.parse(client_input).fetch('policies').sole.fetch('whole_unit_confirmed')).to be(false)
      invalid = client_input.merge('policies' => [client_policy.merge('whole_unit_confirmed' => true)])
      expect { described_class.parse(invalid) }.to raise_error(JrcContactCenter::OperationError)
    end

    it 'combines the client company with queue and team using AND while using OR inside client IDs' do
      values = client_criteria.merge('queue_ids' => %w[11 12], 'team_ids' => ['17'])
      candidate = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: client_input.merge(
        'policies' => [client_policy.merge('criteria' => values)]
      ))
      selector = JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: candidate)
      current = values.merge('unit_id' => '7', 'queue_ids' => ['12'], 'company_ids' => ['42'])
      expect(selector.call(current).fetch('selected_policy_id')).to eq(policy.fetch('id'))
      %w[queue_ids team_ids company_ids].each do |category|
        expect(selector.call(current.merge(category => [])).fetch('selected_policy_id')).to be_nil
      end
    end

    it 'rejects multiple customer companies in one call and always retains the mandatory unit boundary' do
      selector = JrcContactCenter::RecordingPolicySelection.new(unit: unit, definition: client_definition)
      expect { selector.call(client_criteria.merge('unit_id' => '7')) }.to raise_error(JrcContactCenter::OperationError)
      expect { selector.call(client_criteria.merge('unit_id' => '8', 'company_ids' => ['41'])) }
        .to raise_error(JrcContactCenter::OperationError)
      expect(selector.call(client_criteria.merge('unit_id' => '7', 'company_ids' => [])).fetch('selected_policy_id')).to be_nil
    end

    it 'rejects duplicate or malformed client identifiers without converting absent data into issuer criteria' do
      [[%w[41 41], JrcContactCenter::OperationError], [[false], ArgumentError], [['-1'], ArgumentError],
       [['client'], ArgumentError]].each do |ids, error|
        row = client_policy.merge('criteria' => client_criteria.merge('company_ids' => ids))
        expect { described_class.parse(client_input.merge('policies' => [row])) }.to raise_error(error)
      end
      expect(client_definition.fetch('scope_snapshot').fetch('issuer_company_id')).to be_nil
      expect(client_definition.fetch('policies').sole.fetch('criteria').fetch('company_ids')).to eq(%w[41 42])
    end
  end
end
