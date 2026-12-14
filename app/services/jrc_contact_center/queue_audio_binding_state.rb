# frozen_string_literal: true

# One explicitly reviewed local reference. It is never evidence of a live PABX configuration.
class JrcContactCenter::QueueAudioBindingState
  KEY = 'jrc_institutional_audio_binding_v1'
  FIELDS = %w[id unit_id queue_id request_digest status audio_reference actor_user_id actor_account_user_id recorded_at local_only provider_applied].freeze

  def initialize(queue:)
    @queue = queue
  end

  def call
    return unless @queue.settings.key?(KEY)

    value = @queue.settings.fetch(KEY)

    validate!(value)
    value
  end

  def validate!(value)
    valid = value.is_a?(Hash) && value.keys.sort == FIELDS.sort &&
            value['id'].is_a?(String) && JrcContactCenter::CalendarCatalogState::UUID.match?(value['id']) &&
            value['unit_id'] == @queue.unit_id.to_s && value['queue_id'] == @queue.id.to_s &&
            value['request_digest'].is_a?(String) && value['request_digest'].match?(/\A[0-9a-f]{64}\z/) &&
            %w[linked unlinked].include?(value['status']) && value['local_only'] == true && value['provider_applied'] == false
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless valid

    if value['status'] == 'unlinked'
      raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless value['audio_reference'].nil?
      return
    end

    reference = value['audio_reference']
    valid = reference.is_a?(Hash) && reference.keys.sort == %w[asset_id inspection_id sha256 version_id]
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless valid

    version = JrcContactCenter::AudioVersion.where(account_id: @queue.account_id, unit_id: @queue.unit_id,
                                                   audio_asset_id: reference['asset_id']).find_by(id: reference['version_id'])
    proof = version && JrcContactCenter::AudioInspection.where(account_id: @queue.account_id, unit_id: @queue.unit_id,
                                                                audio_version_id: version.id).find_by(id: reference['inspection_id'])
    valid = version && proof && version.sha256 == reference['sha256'] && proof.expected_sha256 == version.sha256
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless valid
  end
end
