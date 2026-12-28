# A mapping is an Account-local, server-authorized contract, never a value
# inferred from a dashboard response. Existing identity mappings remain strict.
class Pabx::ScopeMapping
  KEY = 'scope_mapping'.freeze
  FIELDS = %w[account_id tenant accountcode cdr_identity authorized_by_id authorized_at].freeze
  IDENTIFIER = /\A[0-9A-Za-z_-]{1,64}\z/

  def self.dashboard(payload)
    validate_dashboard!(payload)

    codes = [payload, payload.fetch('filters', {})].select { |entry| entry.key?('accountcode') }.pluck('accountcode')
    valid = codes.all? { |code| identifier?(code) }
    raise Pabx::Error, 'INVALID_RESPONSE' unless valid && codes.any?
    raise Pabx::Error, 'TENANT_MISMATCH' unless codes.map(&:to_s).uniq.one?

    payload.merge('accountcode' => codes.first)
  end

  def self.validate_dashboard!(payload)
    raise Pabx::Error, 'INVALID_RESPONSE' unless payload.is_a?(Hash) && payload.fetch('filters', {}).is_a?(Hash)
    raise Pabx::Error, 'INVALID_RESPONSE' if payload['error'].present? || payload['errors'].present?

    validate_status!(payload)
  end

  def self.validate_status!(payload)
    %w[status success].each do |key|
      raise Pabx::Error, 'INVALID_RESPONSE' if payload.key?(key) && [true, 1, '1', 'ok', 'success'].exclude?(payload[key])
    end
  end

  def self.identifier?(code)
    (code.is_a?(String) || code.is_a?(Integer)) && IDENTIFIER.match?(code.to_s)
  end

  def self.authorize(integration:, actor:, accountcode:, cdr_identity:)
    raise Pundit::NotAuthorizedError unless actor.is_a?(SuperAdmin)

    { 'account_id' => integration.account_id, 'tenant' => integration.pabx_settings.fetch('expected_tenant').to_s,
      'accountcode' => accountcode.to_s, 'cdr_identity' => cdr_identity.to_s,
      'authorized_by_id' => actor.id, 'authorized_at' => Time.current.iso8601 }
  end

  def initialize(integration)
    @integration = integration
    @settings = integration.pabx_settings
  end

  def validate!
    return unless @settings.key?(KEY)

    row = @settings[KEY]
    valid = authorized_row?(row) && valid_contract?(row)
    raise Pabx::Error, 'INVALID_SCOPE_MAPPING' unless valid

    Time.iso8601(row.fetch('authorized_at'))
  rescue ArgumentError
    raise Pabx::Error, 'INVALID_SCOPE_MAPPING'
  end

  def accountcode
    validate!
    @settings.key?(KEY) ? @settings.fetch(KEY).fetch('accountcode') : @settings.fetch('expected_tenant').to_s
  end

  def matches?(returned)
    returned.to_s == accountcode
  end

  def extension_number(technical)
    settings = Pabx::Settings.new(@integration)
    prefix = settings.value('technical_identity', 'plain') == 'tenant_prefix' ? @settings.fetch('expected_tenant').to_s : ''
    number = technical.to_s.delete_prefix(prefix)
    number if number.match?(/\A[0-9]{3,4}\z/) && settings.identity(number) == technical.to_s
  end

  def cdr_matches?(returned, customer: false)
    validate!
    return false unless self.class.identifier?(returned)

    identity = @settings.dig(KEY, 'cdr_identity')
    return identity == "cliente_id:#{returned}" if customer
    return false if identity&.start_with?('cliente_id:')

    expected = identity == 'accountcode' ? accountcode : @settings.fetch('expected_tenant').to_s
    returned.to_s == expected
  end

  private

  def authorized_row?(row)
    row.is_a?(Hash) && row.keys.sort == FIELDS.sort && row['account_id'] == @integration.account_id && authorized_actor?(row)
  end

  def authorized_actor?(row)
    row['authorized_by_id'].is_a?(Integer) && SuperAdmin.exists?(id: row['authorized_by_id']) && row['authorized_at'].is_a?(String)
  end

  def valid_contract?(row)
    row['tenant'] == @settings['expected_tenant'].to_s && IDENTIFIER.match?(row['tenant'].to_s) &&
      IDENTIFIER.match?(row['accountcode'].to_s) &&
      (%w[tenant accountcode].include?(row['cdr_identity']) || /\Acliente_id:[1-9]\d{0,17}\z/.match?(row['cdr_identity'].to_s))
  end
end
