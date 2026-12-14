# frozen_string_literal: true

# Explicit schema-three destination for the existing native recording engine.
# No model, prompt, provider, caller, recording or credentials come from a rule.
class JrcContactCenter::EndingActions::NicoDefinition
  def call(value)
    action = JrcServiceDesk::Input.attributes(value, %w[kind parameters])
    valid = action.keys.sort == %w[kind parameters] && action['kind'] == 'nico' &&
            action['parameters'].is_a?(Hash) && action['parameters'].empty?
    raise JrcContactCenter::OperationError, 'invalid_ending_automation_definition' unless valid

    { 'kind' => 'nico', 'parameters' => {} }
  rescue ArgumentError
    raise JrcContactCenter::OperationError, 'invalid_ending_automation_definition'
  end
end
