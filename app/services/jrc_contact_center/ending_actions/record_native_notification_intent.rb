# frozen_string_literal: true

# Called only by the immutable native success outcome, within its transaction.
# Historical definitions lacking the explicit option create no delivery work.
class JrcContactCenter::EndingActions::RecordNativeNotificationIntent
  def self.call(outcome)
    return unless outcome.outcome == 'succeeded' && outcome.execution_id

    execution = JrcContactCenter::EndingDestinationExecution.where(account_id: outcome.account_id).find(outcome.execution_id)
    return if execution.destination_kind == 'nico' # Native owner is not inferred for an external analysis.

    rule = rule_for(execution)
    return unless owner_notification?(rule)

    raise JrcContactCenter::OperationError, 'ending_notification_intent_requires_native_transaction' unless Account.connection.transaction_open?

    JrcContactCenter::EndingNotificationDelivery.create_or_find_by!(account_id: outcome.account_id, execution: execution)
  end

  def self.owner_notification?(rule)
    rule && rule['notify_owner'] == true &&
      JrcContactCenter::EndingActions::RuleDefinition.typed_schema?(rule['destination_schema_version'])
  end
  private_class_method :owner_notification?

  def self.rule_for(execution)
    version = JrcContactCenter::EndingActionVersion.where(account_id: execution.account_id).find(execution.version_id)
    definition = JrcContactCenter::EndingActions::RuleDefinition.new.call(version.definition)
    definition.fetch('entries').find { |row| row.fetch('code') == execution.rule_code }
  end
  private_class_method :rule_for
end
