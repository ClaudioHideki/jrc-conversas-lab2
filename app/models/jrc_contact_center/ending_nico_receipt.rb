# frozen_string_literal: true

# Bounded native proof of the existing account/call analysis, never another
# analysis store or a fabricated human review. Transcript content is not copied.
class JrcContactCenter::EndingNicoReceipt < JrcContactCenter::ApplicationRecord
  include JrcApprovals::Immutable
  self.record_timestamps = false

  belongs_to :invocation, class_name: 'JrcContactCenter::EndingNicoInvocation', inverse_of: :receipt
  self.filter_attributes += %i[analysis_id registered_call_id analysis_sha256 observed_audio_sha256 source_evidence integrity_sha256]
end
