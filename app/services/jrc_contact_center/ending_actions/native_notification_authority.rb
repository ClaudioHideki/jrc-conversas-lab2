# frozen_string_literal: true

# Shared worker/retry boundary. Current source/destination authority and the
# immutable deactivation barrier apply even after a native target succeeded.
class JrcContactCenter::EndingActions::NativeNotificationAuthority
  def initialize(account:, member:, origin:, execution:)
    @account = account
    @member = member
    @origin = origin
    @execution = execution
  end

  def call
    JrcContactCenter::EndingActions::SelectedDestinationAuthority.new(
      account: @account, member: @member, origin: @origin, attempt: @execution.attempt
    ).call
    rule = JrcContactCenter::EndingActions::PinnedRule.new(account: @account, origin: @origin).call(@execution.rule_code)
    return if rule['notify_owner'] == true && JrcContactCenter::EndingActions::RuleDefinition.typed_schema?(rule['destination_schema_version'])

    raise JrcContactCenter::OperationError, 'ending_action_destination_unavailable'
  end
end
