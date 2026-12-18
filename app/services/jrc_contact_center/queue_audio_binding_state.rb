# frozen_string_literal: true

# One explicitly reviewed local reference. It is never evidence of a live PABX configuration.
class JrcContactCenter::QueueAudioBindingState
  KEY = 'jrc_institutional_audio_binding_v1'
  FIELDS = %w[id unit_id queue_id request_digest status audio_reference actor_user_id actor_account_user_id recorded_at local_only
              provider_applied].freeze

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
    require_valid!(value.is_a?(Hash) && value.keys.sort == FIELDS.sort)
    validate_identity!(value)
    validate_flags!(value)
    return require_valid!(value['audio_reference'].nil?) if value['status'] == 'unlinked'

    validate_reference!(value.fetch('audio_reference'))
  end

  private

  def require_valid!(valid)
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless valid
  end

  def validate_identity!(value)
    require_valid!(value['id'].is_a?(String) && JrcContactCenter::CalendarCatalogState::UUID.match?(value['id']))
    require_valid!(value['unit_id'] == @queue.unit_id.to_s && value['queue_id'] == @queue.id.to_s)
    require_valid!(value['request_digest'].is_a?(String) && value['request_digest'].match?(/\A[0-9a-f]{64}\z/))
  end

  def validate_flags!(value)
    require_valid!(%w[linked unlinked].include?(value['status']) && value['local_only'] == true && value['provider_applied'] == false)
  end

  def validate_reference!(reference)
    require_valid!(reference.is_a?(Hash) && reference.keys.sort == %w[asset_id inspection_id sha256 version_id])
    version = JrcContactCenter::AudioVersion.where(account_id: @queue.account_id, unit_id: @queue.unit_id,
                                                   audio_asset_id: reference['asset_id']).find_by(id: reference['version_id'])
    require_valid!(version && version.sha256 == reference['sha256'])
    validate_inspection!(version, reference)
  end

  def validate_inspection!(version, reference)
    proof = JrcContactCenter::AudioInspection.where(account_id: @queue.account_id, unit_id: @queue.unit_id,
                                                    audio_version_id: version.id).find_by(id: reference['inspection_id'])
    require_valid!(proof && proof.expected_sha256 == version.sha256)
  end
end
