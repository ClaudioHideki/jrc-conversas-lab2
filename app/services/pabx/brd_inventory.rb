# frozen_string_literal: true

# Read-only bRd contract. Do not change account resolution in the legacy client.
class Pabx::BrdInventory
  def initialize(account)
    @account = account
  end

  def call
    allowed = ENV.fetch('JRC_BRD_READ_ACCOUNT_ID', '') == @account.id.to_s
    return { status: 'disabled' } unless allowed && @account.id.to_i.positive?

    integration = @account.telephony_integration
    return { status: 'unconfigured' } unless integration

    settings = Pabx::Settings.new(integration)
    return { status: 'unconfigured' } unless settings.enabled? && settings.configured?

    with_catalog(integration) do |client, mapping|
      queues = read(client, 'dashboard-queue')['queues']
      raise Pabx::Error, 'INVALID_RESPONSE' unless queues.is_a?(Array)

      rows = queues.map { |row| queue(row, mapping) }
      raise Pabx::Error, 'INVALID_RESPONSE' unless rows.uniq { |row| row[:id] }.size == rows.size

      { status: 'ok', queues: rows }
    end
  rescue Pabx::Error
    { status: 'unavailable' }
  end

  def catalog(resource, integration, include_routing: false, **options)
    with_catalog(integration) do |client, mapping|
      result = Pabx::BrdCatalog.new(mapping).fetch(client, resource, **options)
      next Pabx::BrdDirectory.new(client, mapping, 'queues').enrich(result) if resource == 'queues' && !options[:page]

      if include_routing && options[:page] && %w[hours ivr numbers].include?(resource)
        types = resource == 'ivr' ? %w[times] : %w[times custom_groups]
        result[:directories] = types.index_with { |type| Pabx::BrdDirectory.new(client, mapping, type).routes }
      end
      result
    end
  end

  def with_catalog(integration, publication: false, two_factor_code: nil)
    authorize!(integration)

    client = Pabx::Client.new(integration)
    client.login_with_code!(two_factor_code) unless two_factor_code.nil?
    mapping = Pabx::ScopeMapping.new(integration)
    mapping.validate!
    session = publication ? :with_publication_session : :with_verified_session
    client.public_send(session) do
      dashboard = Pabx::ScopeMapping.dashboard(read(client, 'dashboard-extension'))
      verify_code!(dashboard['accountcode'], mapping)
      yield client, mapping, dashboard
    end
  end

  private

  def authorize!(integration)
    raise Pabx::Error, 'FORBIDDEN' unless ENV.fetch('JRC_BRD_READ_ACCOUNT_ID', '') == @account.id.to_s && @account.id.to_i.positive?
    raise Pabx::Error, 'FORBIDDEN' unless integration.account_id == @account.id

    settings = Pabx::Settings.new(integration)
    raise Pabx::Error, 'CONFIGURATION_MISSING' unless settings.enabled? && settings.configured?
    raise Pabx::Error, 'INVALID_ORIGIN' unless settings.data.fetch('base_url').start_with?('https://')
  end

  def read(client, path)
    payload = client.request(:get, "/api/v1/admin/#{path}")
    raise Pabx::Error, 'INVALID_RESPONSE' unless payload.is_a?(Hash) && [true, 1, '1', 'ok', 'success'].include?(payload['status'])

    payload
  end

  def verify_code!(code, mapping)
    valid = (code.is_a?(String) || code.is_a?(Integer)) && code.to_s.match?(/\A[0-9A-Za-z_-]{1,64}\z/)
    raise Pabx::Error, 'TENANT_MISMATCH' unless valid && mapping.matches?(code)
  end

  def queue(row, mapping)
    raise Pabx::Error, 'INVALID_RESPONSE' unless row.is_a?(Hash)

    verify_code!(row['accountcode'], mapping)
    name = row['name']
    id = row['id'].to_s
    valid = id.match?(/\A[1-9][0-9]{0,14}\z/) && name.is_a?(String) && name.strip.length.between?(1, 120)
    raise Pabx::Error, 'INVALID_RESPONSE' unless valid

    { id: id, name: name.strip }
  end
end
