# frozen_string_literal: true

class Pabx::MonitorSnapshot
  STATES = {
    'FREE' => 'available', 'BUSY' => 'busy', 'REGISTERED' => 'registered',
    'DIALING' => 'dialing', 'HOLD' => 'hold', 'IN_CALL' => 'in_call', 'RINGING' => 'ringing', 'UNREGISTERED' => 'disconnected'
  }.freeze

  def initialize(account)
    @account = account
  end

  def call
    integration = @account.telephony_integration
    return { status: 'not_configured' } unless integration

    settings = Pabx::Settings.new(integration)
    return { status: 'not_configured' } unless settings.enabled? && settings.configured?

    provider = Pabx::Provider.new(integration)

    dashboard = provider.verify_scope!
    tenant = dashboard.fetch('accountcode').to_s
    validate_dashboard!(dashboard, tenant)
    extensions = dashboard.fetch('statusMap')
    active = active_extensions(dashboard['extensionsInCall'], tenant)
    queues = queue_inventory(provider)
    {
      status: 'ok', observed_at: Time.current.iso8601, account_name: @account.name,
      active_calls_available: !active.nil?,
      agents: agents(provider.settings, extensions, active, tenant),
      queues: queues&.map { |queue| { name: queue.fetch(:name) } }&.uniq,
      waiting_calls: waiting_calls(provider, queues)
    }
  end

  private

  def validate_dashboard!(dashboard, tenant)
    nested_tenant = dashboard['filters']['accountcode'] if dashboard['filters'].is_a?(Hash)
    raise Pabx::Error, 'TENANT_MISMATCH' if nested_tenant && nested_tenant.to_s != tenant
    raise Pabx::Error, 'INVALID_RESPONSE' if [false, 0, '0', 'error', 'failed'].include?(dashboard['status'])
    raise Pabx::Error, 'INVALID_RESPONSE' unless dashboard['statusMap'].is_a?(Hash)
  end

  def active_extensions(entries, tenant)
    return unless entries.is_a?(Array)

    entries.map do |entry|
      if entry.is_a?(Hash)
        return nil if entry['accountcode'] && entry['accountcode'].to_s != tenant

        entry = entry['extension'] || entry['name'] || entry['ramal']
      end
      id = entry.to_s.sub(%r{\A(?:PJSIP|SIP)/}, '')
      return nil unless id.match?(/\A[0-9A-Za-z_-]{1,84}\z/)

      id
    end.to_set
  end

  def agents(settings, extensions, active, tenant)
    teams = TeamMember.joins(:team).where(teams: { account_id: @account.id }).pluck(:user_id, 'teams.name').group_by(&:first)
    credentials = @account.sip_credentials.where(enabled: true, user_id: @account.users.select(:id)).includes(:user)
    credentials.group_by(&:extension).filter_map do |extension, linked|
      next unless extension.to_s.match?(/\A[0-9]{1,20}\z/)

      technical = settings.identity(extension)
      entry = extensions[technical]
      next if entry.is_a?(Hash) && entry['accountcode'] && entry['accountcode'].to_s != tenant

      status = entry.is_a?(Hash) ? entry['status'] : entry
      {
        extension: extension, name: linked.map { |credential| credential.user.name }.uniq.sort.join(', '),
        teams: linked.flat_map { |credential| teams.fetch(credential.user_id, []).map(&:last) }.uniq.sort,
        state: active&.include?(technical) ? 'in_call' : STATES.fetch(status, 'unknown')
      }
    end.sort_by { |agent| [agent[:name].downcase, agent[:extension]] }
  end

  def waiting_calls(provider, queues)
    return if queues.nil?

    ids = queues.map { |queue| queue[:id] }
    return if ids.any?(&:nil?)

    provider.monitor_waiting_calls(ids.uniq)
  rescue Pabx::Error
    nil
  end

  def queue_inventory(provider)
    provider.monitor_queues
  rescue Pabx::Error
    nil
  end
end
