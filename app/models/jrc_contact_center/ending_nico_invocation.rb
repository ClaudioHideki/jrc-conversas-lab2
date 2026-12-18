# frozen_string_literal: true

# One durable admission before external work. A redelivery must not turn an
# uncertain invocation into a second automatic AI request.
class JrcContactCenter::EndingNicoInvocation < JrcContactCenter::ApplicationRecord
  include JrcApprovals::Immutable
  self.record_timestamps = false

  belongs_to :attempt, class_name: 'JrcContactCenter::EndingDestinationAttempt'
  belongs_to :recording, class_name: 'TelephonyCallRecord', optional: true
  has_one :receipt, class_name: 'JrcContactCenter::EndingNicoReceipt', foreign_key: :invocation_id,
                    inverse_of: :invocation, dependent: :restrict_with_exception

  self.filter_attributes += %i[source_evidence integration_sha256 integrity_sha256]
end
