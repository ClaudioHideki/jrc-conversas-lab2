require 'digest'
require 'json'
require 'time'

# A server-side attestation for an archived inbox and a bounded period of use.
class JrcBroker::LegacyTimelineBinding
  ENV_KEY = 'JRC_LEGACY_TIMELINE_BINDINGS_JSON'.freeze
  UUID = /\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z/
  E164 = /\A\+[1-9][0-9]{7,14}\z/
  SHA256 = /\A[0-9a-f]{64}\z/
  TIMESTAMP = /\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z\z/
  IDS = %w[account_id current_inbox_id legacy_inbox_id legacy_channel_id].freeze
  TIMES = %w[legacy_channel_updated_at valid_from cutover_at].freeze
  CHANNEL_TYPES = %w[Channel::Api Channel::Whatsapp].freeze

  attr_reader :legacy_inbox_id, :valid_from, :cutover_at, :revision, :legacy_history_account_identity

  def self.lookup(raw, account_id:, inbox_id:)
    return if raw.nil? || raw.bytesize > 65_536

    config = JSON.parse(raw)
    return unless config.is_a?(Array)

    candidates = config.select { |row| row.is_a?(Hash) && row.values_at('account_id', 'current_inbox_id') == [account_id, inbox_id] }
    return unless candidates.one?

    new(candidates.first)
  rescue JSON::ParserError, ArgumentError
    nil
  end

  def initialize(row)
    @row = row.freeze
    @legacy_inbox_id = row.fetch('legacy_inbox_id', nil)
    @valid_from, @cutover_at = row.values_at('valid_from', 'cutover_at').map { |value| parse_time(value) }
    @legacy_channel_updated_at = parse_time(row['legacy_channel_updated_at'])
    @legacy_history_account_identity = row['legacy_history_account_identity']
    raise ArgumentError unless valid?

    @revision = Digest::SHA256.hexdigest(JSON.generate(row.sort.to_h))
  end

  def matches_current?(binding)
    return false unless matches_current_scope?(binding)

    origin = binding.connection_state.to_h['origin']
    return false unless origin.is_a?(Hash) && !origin['suspended'] && !origin['conflict']
    return false unless origin.values_at('integrationId', 'instanceId', 'inboxId') == current_scope
    return false unless origin['identityRevision'] == @row['identity_revision']

    snapshot = JrcBroker::OriginSnapshot.project(binding)
    return false unless snapshot['number_status'] == 'VERIFIED'

    phone = snapshot['own_number'].to_s
    E164.match?(phone) && Digest::SHA256.hexdigest(phone) == @row['number_sha256']
  end

  def refreshable_current?(binding)
    return false unless matches_current_scope?(binding)

    origin = binding.connection_state.to_h['origin']
    origin.nil? || (origin.is_a?(Hash) && origin['identityRevision'] == @row['identity_revision'] && !origin['conflict'])
  end

  def matches_legacy?(inbox)
    return false unless inbox && inbox.account_id == @row['account_id'] && inbox.id == legacy_inbox_id
    return false unless [inbox.channel_type, inbox.channel_id] == @row.values_at('legacy_channel_type', 'legacy_channel_id')

    inbox.channel&.updated_at == @legacy_channel_updated_at
  end

  private

  def matches_current_scope?(binding)
    binding && [binding.integration_id, binding.instance_id, binding.inbox_id] == current_scope
  end

  def current_scope
    @row.values_at('integration_id', 'instance_id', 'current_inbox_id')
  end

  def parse_time(value)
    raise ArgumentError unless value.is_a?(String) && TIMESTAMP.match?(value)

    Time.iso8601(value)
  end

  def valid?
    @row.values_at(*IDS).all? { |id| id.is_a?(Integer) && id.positive? } &&
      @row['current_inbox_id'] != legacy_inbox_id && CHANNEL_TYPES.include?(@row['legacy_channel_type']) &&
      @row.values_at('integration_id', 'instance_id').all? { |value| UUID.match?(value.to_s) } &&
      @row['identity_revision'].is_a?(Integer) && @row['identity_revision'] >= 0 &&
      SHA256.match?(@row['number_sha256'].to_s) && valid_from < cutover_at &&
      (legacy_history_account_identity.nil? || UUID.match?(legacy_history_account_identity.to_s))
  end
end
