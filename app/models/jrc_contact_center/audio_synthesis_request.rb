# frozen_string_literal: true

# Technical request receipt, not a second audio catalog or authority source.
class JrcContactCenter::AudioSynthesisRequest < JrcContactCenter::ApplicationRecord
  include JrcContactCenter::AdministrativeAuditable

  self.filter_attributes += %i[input_parameters provenance configuration_fingerprint input_digest idempotency_key blob_id]
  belongs_to :unit, class_name: 'JrcContactCenter::Unit'
  belongs_to :blob, class_name: 'ActiveStorage::Blob', optional: true
  belongs_to :saved_version, class_name: 'JrcContactCenter::AudioVersion', optional: true

  validates :state, inclusion: { in: %w[processing ready saved failed uncertain cancelled] }
  validates :idempotency_key, format: { with: /\A[A-Za-z0-9_-]{16,100}\z/ }
  validates :input_digest, :configuration_fingerprint, format: { with: /\A[0-9a-f]{64}\z/ }
  validates :configuration, :scope_snapshot, presence: true
  validates :input_parameters, presence: true, unless: -> { state == 'cancelled' }
end
