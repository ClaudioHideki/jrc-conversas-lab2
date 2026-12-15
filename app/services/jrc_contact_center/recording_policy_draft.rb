# frozen_string_literal: true

require 'digest'

# Local configuration intent only. No provider command, recording or deletion.
class JrcContactCenter::RecordingPolicyDraft
  KEY = 'jrc_contact_center_recording_policy_draft_v1'
  FIELDS = %w[mode queue_scope queue_ids notice retention_days].freeze
  REVIEW_FIELDS = (FIELDS + %w[whole_unit_confirmed]).freeze
  SCHEMA_FIELDS = { 1 => FIELDS, 2 => REVIEW_FIELDS }.freeze
  MODES = %w[automatic on_demand].freeze
  SCOPES = %w[unit selected_queues].freeze
  MAX_JSON_INTEGER = 9_007_199_254_740_991
  ERROR = 'invalid_recording_policy_draft'

  def self.parse(values)
    return JrcContactCenter::RecordingPolicySetDefinition.parse(values) if values.is_a?(Hash) && values.key?('schema_version')

    new(values).call
  end

  def self.build(unit:, values:)
    parse(values).merge('scope_snapshot' => scope_snapshot(unit))
  end

  def self.scope_snapshot(unit)
    { 'account_id' => unit.account_id.to_s, 'unit_id' => unit.id.to_s,
      'issuer_company_id' => unit.settings['issuer_company_id'].presence&.to_s,
      'business_unit_id' => unit.settings['business_unit_id'].presence&.to_s }
  end

  def self.stored(unit)
    return unless unit.settings.key?(KEY)

    value = unit.settings.fetch(KEY)
    if value.is_a?(Hash) && JrcContactCenter::RecordingPolicySetDefinition.supported_version?(value['schema_version'])
      return JrcContactCenter::RecordingPolicySetDefinition.stored(unit, value)
    end

    raise JrcContactCenter::OperationError, ERROR unless valid_legacy_shape?(value)

    parsed = build(unit: unit, values: value.except('schema_version', 'scope_snapshot'))
    raise JrcContactCenter::OperationError, ERROR unless parsed == value

    parsed
  end

  def self.valid_legacy_shape?(value)
    fields = value.is_a?(Hash) && SCHEMA_FIELDS[value['schema_version']]
    fields && value.keys.sort == (fields + %w[schema_version scope_snapshot]).sort
  end
  private_class_method :valid_legacy_shape?

  # Existing v1 snapshots remain readable. A new whole-unit write requires a
  # fresh explicit review; operational configuration permission is checked by its native controller.
  def self.require_current_confirmation!(definition)
    if JrcContactCenter::RecordingPolicySetDefinition.supported_version?(definition['schema_version'])
      return JrcContactCenter::RecordingPolicySetDefinition.parse(definition.slice('schema_version', 'policies'))
    end
    return unless definition.fetch('queue_scope') == 'unit'
    return if definition['whole_unit_confirmed'] == true

    raise JrcContactCenter::OperationError.new('recording_policy_unit_confirmation_required', status: :unprocessable_entity)
  end

  def self.authorize_queues!(unit:, definition:, scope:, context: nil)
    if JrcContactCenter::RecordingPolicySetDefinition.supported_version?(definition['schema_version'])
      raise Pundit::NotAuthorizedError unless context

      return JrcContactCenter::RecordingPolicySetScope.new(unit: unit, context: context, definition: definition).authorize!
    end

    scope.where(account_id: unit.account_id, unit_id: unit.id).find(definition.fetch('queue_ids'))
    true
  end

  def self.audit_snapshot(definition)
    if JrcContactCenter::RecordingPolicySetDefinition.supported_version?(definition['schema_version'])
      return JrcContactCenter::RecordingPolicySetDefinition.audit_snapshot(definition)
    end

    definition.except('notice').merge('notice_present' => definition.fetch('notice').present?,
                                      'notice_sha256' => Digest::SHA256.hexdigest(definition.fetch('notice')))
  end

  def initialize(values)
    @values = values
  end

  def call
    invalid! unless @values.is_a?(Hash)
    reviewed = @values.key?('whole_unit_confirmed')
    schema_version = reviewed ? 2 : 1
    fields = SCHEMA_FIELDS.fetch(schema_version)
    invalid! unless @values.keys.sort == fields.sort
    invalid! unless MODES.include?(@values['mode']) && SCOPES.include?(@values['queue_scope'])

    result = { 'schema_version' => schema_version, 'mode' => @values.fetch('mode'), 'queue_scope' => @values.fetch('queue_scope'),
               'queue_ids' => queue_ids, 'notice' => notice, 'retention_days' => retention_days }
    result['whole_unit_confirmed'] = whole_unit_confirmation if reviewed
    result
  end

  private

  def whole_unit_confirmation
    value = @values.fetch('whole_unit_confirmed')
    expected = @values.fetch('queue_scope') == 'unit'
    invalid! unless value == expected

    value
  end

  def queue_ids
    raw = @values.fetch('queue_ids')
    invalid! unless raw.is_a?(Array)

    ids = raw.map { |value| JrcServiceDesk::Input.id(value) }.uniq.sort
    valid = @values.fetch('queue_scope') == 'unit' ? ids.empty? : ids.any?
    invalid! unless valid

    ids.map(&:to_s)
  end

  def notice
    value = @values.fetch('notice')
    invalid! unless value.is_a?(String) && value.length <= 1000 && value.bytesize <= 4000

    value
  end

  def retention_days
    value = @values.fetch('retention_days')
    return if value.nil?

    invalid! unless value.is_a?(Integer) && value.positive? && value <= MAX_JSON_INTEGER
    value
  end

  def invalid!
    raise JrcContactCenter::OperationError, ERROR
  end
end
