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

    client = Pabx::Client.new(integration)
    mapping = Pabx::ScopeMapping.new(integration)
    mapping.validate!
    dashboard = read(client, 'dashboard-extension')
    verify_identity!(dashboard, mapping)
    queues = read(client, 'dashboard-queue')['queues']
    raise Pabx::Error, 'INVALID_RESPONSE' unless queues.is_a?(Array)

    rows = queues.map { |row| queue(row, mapping) }
    raise Pabx::Error, 'INVALID_RESPONSE' unless rows.uniq { |row| row[:id] }.size == rows.size

    { status: 'ok', queues: rows }
  rescue Pabx::Error
    { status: 'unavailable' }
  end

  def catalog(resource, integration, **options)
    with_catalog(integration) do |client, mapping|
      Pabx::BrdCatalog.new(mapping).fetch(client, resource, **options)
    end
  end

  def with_catalog(integration, publication: false)
    raise Pabx::Error, 'FORBIDDEN' unless ENV.fetch('JRC_BRD_READ_ACCOUNT_ID', '') == @account.id.to_s && @account.id.to_i.positive?
    raise Pabx::Error, 'FORBIDDEN' unless integration.account_id == @account.id

    settings = Pabx::Settings.new(integration)
    raise Pabx::Error, 'CONFIGURATION_MISSING' unless settings.enabled? && settings.configured?
    raise Pabx::Error, 'INVALID_ORIGIN' unless settings.data.fetch('base_url').start_with?('https://')

    client = Pabx::Client.new(integration)
    mapping = Pabx::ScopeMapping.new(integration)
    mapping.validate!
    session = publication ? :with_publication_session : :with_verified_session
    client.public_send(session) do
      verify_identity!(read(client, 'dashboard-extension'), mapping)
      yield client, mapping
    end
  end

  private

  def read(client, path)
    payload = client.request(:get, "/api/v1/admin/#{path}")
    raise Pabx::Error, 'INVALID_RESPONSE' unless payload.is_a?(Hash) && [true, 1, '1', 'ok', 'success'].include?(payload['status'])

    payload
  end

  def verify_identity!(dashboard, mapping)
    filters = dashboard.fetch('filters', {})
    raise Pabx::Error, 'INVALID_RESPONSE' unless filters.is_a?(Hash)

    keys = [dashboard, filters].select { |item| item.key?('accountcode') }
    raise Pabx::Error, 'TENANT_MISMATCH' if keys.empty?

    keys.each { |item| verify_code!(item['accountcode'], mapping) }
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
