# frozen_string_literal: true

# Explicit versioned criteria on the existing unit setting. Historical v1/v2/v3 remain readable.
class JrcContactCenter::RecordingPolicySetDefinition
  FIELDS = %w[active criteria id mode name notice priority retention_days whole_unit_confirmed].freeze
  ERROR = 'invalid_recording_policy_set'

  def self.parse(values)
    new(values).call
  end

  def self.supported_version?(value)
    value.is_a?(Integer) && [3, 4].include?(value)
  end

  def self.stored(unit, value)
    valid = value.keys.sort == %w[criteria_revision policies schema_version scope_snapshot] && valid_digest?(value['criteria_revision'])
    raise JrcContactCenter::OperationError, ERROR unless valid

    definition = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: value.slice('schema_version', 'policies'))
    expected = definition.merge('criteria_revision' => value.fetch('criteria_revision'))
    raise JrcContactCenter::OperationError, ERROR unless expected == value

    expected
  end

  def self.valid_digest?(value)
    value.is_a?(String) && value.valid_encoding? && value.match?(/\A[a-f0-9]{64}\z/)
  end

  # Model invariant only; native controller still requires the current actor and reviewed context.
  def self.validate_unit_references!(unit:, definition:)
    policies = definition.fetch('policies')
    provider = policies.any? { |row| JrcContactCenter::RecordingPolicyCriteria.provider_criteria?(row.fetch('criteria')) }
    raise JrcContactCenter::OperationError, 'recording_policy_catalog_unavailable' if provider

    queue_ids = selected_reference_ids(policies, 'queue_ids')
    team_ids = selected_reference_ids(policies, 'team_ids')
    unit.queues.where(account_id: unit.account_id).find(queue_ids)
    raise ActiveRecord::RecordNotFound unless unit_team_references?(unit, team_ids)

    validate_company_references!(unit, definition)
    true
  end

  def self.selected_reference_ids(policies, category)
    policies.flat_map { |row| row.fetch('criteria').fetch(category) }.map(&:to_i).uniq.sort
  end

  def self.unit_team_references?(unit, team_ids)
    teams = unit.account.teams.where(id: team_ids).order(:id).pluck(:id)
    linked = JrcContactCenter::TeamQueueLink.where(account_id: unit.account_id, team_id: team_ids,
                                                   queue_id: unit.queues.select(:id)).distinct.pluck(:team_id).sort
    teams == team_ids && linked == teams
  end

  def self.validate_company_references!(unit, definition)
    return if definition.fetch('schema_version') == 3

    ids = selected_reference_ids(definition.fetch('policies'), 'company_ids')
    JrcContactCenter::RecordingPolicyCompanies.validate_references!(unit.account, ids)
  end

  private_class_method :selected_reference_ids, :unit_team_references?, :validate_company_references!

  def self.audit_snapshot(definition)
    entries = definition.fetch('policies').map do |policy|
      policy.except('notice').merge('notice_present' => policy.fetch('notice').present?,
                                    'notice_sha256' => Digest::SHA256.hexdigest(policy.fetch('notice')))
    end
    definition.merge('policies' => entries)
  end

  def initialize(values)
    @values = values
  end

  def call
    invalid! unless valid_set?

    policies = @values.fetch('policies').map { |row| policy(row) }
    invalid! unless policies.pluck('id').uniq.length == policies.length
    { 'schema_version' => @values.fetch('schema_version'), 'policies' => policies.sort_by { |row| [row.fetch('priority'), row.fetch('id')] } }
  end

  private

  def valid_set?
    @values.is_a?(Hash) && @values.keys.sort == %w[policies schema_version] &&
      self.class.supported_version?(@values['schema_version']) && @values['policies'].is_a?(Array)
  end

  def policy(value)
    invalid! unless value.is_a?(Hash) && value.keys.sort == FIELDS
    invalid! unless valid_identity?(value) && [true, false].include?(value['active'])

    criteria = JrcContactCenter::RecordingPolicyCriteria.parse(value.fetch('criteria'), schema_version: @values.fetch('schema_version'))
    legacy = base_attributes(value, criteria)
    confirmation!(value, criteria)
    legacy.merge('id' => value.fetch('id').downcase, 'name' => value.fetch('name').strip,
                 'priority' => value.fetch('priority'), 'active' => value.fetch('active'), 'criteria' => criteria,
                 'whole_unit_confirmed' => value.fetch('whole_unit_confirmed'))
  end

  def valid_identity?(value)
    valid_id?(value['id']) && valid_name?(value['name']) && valid_priority?(value['priority'])
  end

  def valid_id?(value)
    value.is_a?(String) && value.valid_encoding? && value.match?(/\A[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}\z/i)
  end

  def valid_name?(value)
    value.is_a?(String) && value.valid_encoding? && value.strip.length.between?(1, 160) &&
      value.bytesize <= 640 && value.exclude?("\0")
  end

  def valid_priority?(value)
    value.is_a?(Integer) && value.abs <= JrcContactCenter::RecordingPolicyDraft::MAX_JSON_INTEGER
  end

  def base_attributes(value, criteria)
    notice = value['notice']
    invalid! unless notice.is_a?(String) && notice.valid_encoding? && notice.exclude?("\0")

    ids = criteria.fetch('queue_ids')
    legacy = value.slice('mode', 'notice', 'retention_days').merge(
      'queue_scope' => ids.empty? ? 'unit' : 'selected_queues', 'queue_ids' => ids
    )
    JrcContactCenter::RecordingPolicyDraft.parse(legacy).slice('mode', 'notice', 'retention_days')
  end

  def confirmation!(value, criteria)
    whole = JrcContactCenter::RecordingPolicyCriteria.whole_unit?(criteria)
    return if value.fetch('whole_unit_confirmed') == whole

    error = whole ? 'recording_policy_unit_confirmation_required' : ERROR
    raise JrcContactCenter::OperationError, error
  end

  def invalid!
    raise JrcContactCenter::OperationError, ERROR
  end
end
