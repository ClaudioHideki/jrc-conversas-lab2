# frozen_string_literal: true

# Provider-only test states. Never loaded by the product or a production initializer.
# The original owned media marker remains unchanged and retains its exact keys.
module SyntheticRecordedCallQualityReadState
  KEY = 'jrc_cc_owned_quality_read_state'
  MODES = %w[available absent unavailable processando erro concluido factors_reported factors_empty factors_invalid].freeze

  def self.read(account, record, marker)
    SyntheticRecordedCallMedia.validate_environment!
    value = account.settings[KEY]
    return 'available' if value.nil?

    raise 'Exact owned quality read state required' unless valid_state?(value, marker)

    value['recording_id'] == record.id ? value.fetch('mode') : 'available'
  end

  def self.change(account_id, recording_id, mode)
    raise ArgumentError, 'Unknown owned quality read state' unless MODES.include?(mode)

    account, marker, record = SyntheticRecordedCallQuality.owned_record(account_id, id: recording_id)
    account.with_lock do
      raise 'Owned source changed; state remains preserved' unless SyntheticRecordedCallMedia.control!(account) == marker

      account.update!(settings: settings_for(account, record, marker, mode))
    end
    { source_sha: ENV.fetch('GITHUB_SHA'), account_id: account.id.to_s, recording_id: record.id.to_s, mode: mode,
      review_count: JrcContactCenter::QualityReviewRevision.where(account: account, recording: record).count }
  end

  def self.valid_state?(value, marker)
    value.is_a?(Hash) && value.keys.sort == %w[mode recording_id source_sha] &&
      value['source_sha'] == marker.fetch('source_sha') && (MODES - ['available']).include?(value['mode']) &&
      marker.fetch('record_ids').include?(value['recording_id'])
  end

  def self.settings_for(account, record, marker, mode)
    read(account, record, marker)
    current = account.settings[KEY]
    raise 'Another owned read state remains preserved' if current && current.fetch('recording_id') != record.id
    return account.settings.except(KEY) if mode == 'available'

    value = { 'source_sha' => marker.fetch('source_sha'), 'recording_id' => record.id, 'mode' => mode }
    account.settings.merge(KEY => value)
  end
  private_class_method :valid_state?, :settings_for
end
