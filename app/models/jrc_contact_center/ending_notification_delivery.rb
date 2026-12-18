# frozen_string_literal: true

# Technical delivery state, not an inbox or a second business destination.
# The database preserves terminal success even after the native notice is deleted.
class JrcContactCenter::EndingNotificationDelivery < JrcContactCenter::ApplicationRecord
  STATES = %w[pending failed blocked delivered].freeze
  RESULTS = %w[completed authorization_denied reference_unavailable recipient_unassigned
               deactivated operation_unavailable delivery_failure].freeze

  belongs_to :execution, class_name: 'JrcContactCenter::EndingDestinationExecution'
  attr_readonly :account_id, :execution_id, :created_at
  validates :state, inclusion: { in: STATES }
  validates :result_code, inclusion: { in: RESULTS }, allow_nil: true
  validates :attempt_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  after_commit :dispatch_pending, on: %i[create update], if: -> { previously_new_record? || saved_change_to_state? }

  private

  def dispatch_pending
    JrcContactCenter::EndingActions::DispatchNativeNotification.call(self) if state == 'pending'
  end
end
