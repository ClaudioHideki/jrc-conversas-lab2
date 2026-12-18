# frozen_string_literal: true

# Reuses the existing audit rows; never another notification/event ledger.
# Current source and target authority apply before counts and pagination.
class JrcContactCenter::RecordingNotificationTimeline < JrcContactCenter::RecordingActionTimelineEvents
  def call
    deliveries = visible_deliveries
    rows = Audited.audit_class.where(associated: @account, auditable_type: JrcContactCenter::EndingNotificationDelivery.name,
                                     auditable_id: deliveries.select(:id), comment: JrcContactCenter::EndingActions::NativeNotificationAudit::COMMENT)
    page(rows) { |row| notification_event(row, deliveries) }
  end

  private

  def visible_deliveries
    origins = JrcContactCenter::RecordingActionTimelineOrigins.new(account: @account, member: @member, call: @call).call(required: true)
    executions = JrcContactCenter::EndingDestinationExecution.where(account: @account, origin_id: origins.select(:id))
    rows = JrcContactCenter::EndingNotificationDelivery.where(account: @account, execution_id: executions.select(:id))
    reader = JrcContactCenter::EndingActions::DestinationTargetReference.new(member: @member)
    visible = []
    rows.includes(:execution).find_each { |row| visible << row.id if reader.call(row.execution) }
    rows.where(id: visible)
  end

  def notification_event(audit, deliveries)
    delivery = deliveries.includes(:execution).find(audit.auditable_id)
    execution = delivery.execution
    reference = JrcContactCenter::EndingActions::DestinationTargetReference.new(member: @member).call(execution)
    current = @target.call(reference)
    raise Pundit::NotAuthorizedError unless current[:target]

    state = recorded_state(audit)
    author = actor(audit.user_id, kind: audit.user_type == 'User' ? 'user' : 'unknown')
    event(audit, 'notice', 'notification_delivery', "ending_notification.#{state}",
          actor: author, correlation: execution.effect_key).merge(current).merge(notification_state: state)
  end

  def recorded_state(audit)
    transition = audit.audited_changes['state']
    valid = transition.is_a?(Array) && transition.size == 2 &&
            transition.all? { |state| JrcContactCenter::EndingNotificationDelivery::STATES.include?(state) }
    raise JrcContactCenter::OperationError, 'recording_notification_history_unavailable' unless valid

    transition.last
  end
end
