# frozen_string_literal: true

# Resolves local intent only. It neither starts recording nor claims provider acceptance.
class JrcContactCenter::RecordingPolicySelection
  def initialize(unit:, definition:)
    @unit = unit
    @definition = definition
    expected = JrcContactCenter::RecordingPolicyDraft.scope_snapshot(unit)
    raise JrcContactCenter::OperationError, 'recording_policy_scope_changed' unless definition['scope_snapshot'] == expected
  end

  def call(context)
    rows = matching(context).sort_by { |row| [row.fetch('priority'), row.fetch('id')] }
    selected = rows.first
    conflict! if selected && rows.count { |row| row.fetch('priority') == selected.fetch('priority') } > 1
    { 'selected_policy_id' => selected&.fetch('id'), 'matching_policy_ids' => rows.pluck('id'),
      'priority' => selected&.fetch('priority'), 'mode' => selected&.fetch('mode'),
      'retention_days' => selected&.fetch('retention_days'), 'applied' => false, 'provider_state' => 'not_verified' }
  end

  def validate_priorities!(contexts)
    contexts.each do |context|
      conflict! if matching(context).group_by { |row| row.fetch('priority') }.any? { |_priority, rows| rows.length > 1 }
    end
    true
  end

  private

  def matching(context)
    keys = ['unit_id', *JrcContactCenter::RecordingPolicyCriteria::CATEGORIES].sort
    valid = context.is_a?(Hash) && context.keys.sort == keys && context['unit_id'] == @unit.id.to_s && array_categories?(context)
    raise JrcContactCenter::OperationError, 'invalid_recording_policy_context' unless valid

    @definition.fetch('policies').select do |row|
      row.fetch('active') && JrcContactCenter::RecordingPolicyCriteria.matches?(row.fetch('criteria'), context)
    end
  end

  def array_categories?(context)
    JrcContactCenter::RecordingPolicyCriteria::CATEGORIES.all? { |key| context[key].is_a?(Array) }
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('recording_policy_priority_conflict', status: :conflict)
  end
end
