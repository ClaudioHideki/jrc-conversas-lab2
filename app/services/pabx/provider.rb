class Pabx::Provider
  attr_reader :settings
  EXTENSION_STATUSES = %w[FREE BUSY RINGING UNREGISTERED REGISTERED].freeze

  def initialize(integration)
    @integration = integration
    @settings = Pabx::Settings.new(integration)
    @client = Pabx::Client.new(integration)
  end

  def dashboard
    payload = @client.request(:get, '/api/v1/admin/dashboard-extension')
    Pabx::ScopeMapping.dashboard(payload)
  end

  def verify_scope!
    result = dashboard
    raise Pabx::Error, 'TENANT_MISMATCH' unless Pabx::ScopeMapping.new(@integration).matches?(result['accountcode'])

    result
  end

  def extensions
    verified_catalog('extensions')
  end

  def search_extension(extension)
    settings.identity(extension)
    verified_request(:post, '/api/v1/admin/ramais/search', { search: extension.to_s })
  end

  def web_extensions
    verified_request(:get, '/api/v1/admin/ramais/web')
  end

  def trunks
    verified_request(:get, '/api/v1/admin/ramais/my-trunks')
  end

  def extension_status(dashboard, extension)
    raise Pabx::Error, 'TENANT_MISMATCH' unless Pabx::ScopeMapping.new(@integration).matches?(dashboard.fetch('accountcode'))

    technical = settings.identity(extension)
    entry = dashboard['statusMap'].is_a?(Hash) ? dashboard['statusMap'][technical] : nil
    state = entry.is_a?(Hash) ? entry['status'] : entry
    status = EXTENSION_STATUSES.include?(state) ? state : 'unknown'
    account = @integration.account
    credentials = account.sip_credentials.includes(:user).where(extension: extension.to_s, user_id: account.users.select(:id))
    collaborators = credentials.map { |credential| { user_id: credential.user_id, name: credential.user.name, enabled: credential.enabled? } }
    { extension: extension.to_s, technical_extension: technical, technical_status: status, collaborators: collaborators }
  end

  def dids
    verified_catalog('numbers')
  end

  def queues
    verified_catalog('queues')
  end

  def monitor_queues
    payload = @client.request(:get, '/api/v1/admin/dashboard-queue')
    expected = Pabx::ScopeMapping.new(@integration).accountcode
    rows = payload['queues'] if payload.is_a?(Hash)
    raise Pabx::Error, 'INVALID_RESPONSE' unless rows.is_a?(Array)
    raise Pabx::Error, 'INVALID_RESPONSE' if [false, 0, '0', 'error', 'failed'].include?(payload['status'])
    rows.map { |row| monitor_queue(row, expected) }.uniq
  end

  def monitor_waiting_calls(queue_ids)
    self.class.waiting_calls(@client, Pabx::ScopeMapping.new(@integration), queue_ids)
  end

  def self.waiting_calls(client, mapping, queue_ids)
    queue_totals(client, mapping, queue_ids)&.fetch(:waiting_calls, nil)
  end

  def self.queue_totals(client, mapping, queue_ids)
    return if queue_ids.empty?

    payload = client.request(:post, '/api/v1/admin/dashboard-queue/search', { 'queue' => queue_ids }, recording: false)
    return unless payload.is_a?(Hash) && payload['status'] == 'success'

    return unless waiting_scope?(payload['payload'], mapping, queue_ids)

    queue_metrics(payload)
  end

  def self.queue_metrics(payload)
    fields = { waiting_calls: 'waitingCalls', participants_count: 'totalAgent', distinct_agents: 'totalAgentUnique' }
    fields.transform_values do |key|
      value = payload[key]
      value if value.is_a?(Integer) && value >= 0
    end
  end

  def self.waiting_scope?(details, mapping, queue_ids)
    return unless details.is_a?(Hash) && details['status'] == 'ok'

    filters = details['filters']
    return unless filters.is_a?(Hash)
    return if filters.key?('accountcode') && !mapping.matches?(filters['accountcode'])

    same_queues?(filters['queues'], queue_ids)
  end

  def self.same_queues?(echoed, queue_ids)
    echoed.is_a?(Array) && echoed.to_set { |entry| monitor_queue_id(entry) } == queue_ids.to_set
  end

  def call_history(from:, to:, page:, extension: nil)
    parameter = validate_history!(from, to, page)
    settings.identity(extension) if extension
    zone = history_zone
    first = from.in_time_zone(zone)
    last = to.in_time_zone(zone)
    params = { datainicial: first.to_date.iso8601, datafinal: last.to_date.iso8601,
               horainicial: first.strftime('%H:%M'), horafinal: last.strftime('%H:%M'), paginacao: settings.value('cdr_page_size', 20) }
    params[parameter.to_sym] = page if parameter.present?
    params[:ramais] = extension.to_s if extension
    Pabx::Contract.new(settings).page(verified_request(:post, '/api/v1/admin/relatorio-cdr/search', params))
  end

  def recordings_access
    raise Pabx::Error, 'HISTORY_DISABLED' unless settings.enabled?
    result = verified_request(:get, '/api/v1/admin/relatorio-cdr/gravacoes-solicitadas')
    valid = result.is_a?(Hash) && result['solicitacoes'].is_a?(Hash) && result['solicitacoes']['data'].is_a?(Array)
    raise Pabx::Error, 'INVALID_RESPONSE' unless valid

    'accessible_not_homologated'
  end

  def recording(record)
    authorize_recording!(record)
    result = verified_request(:post, '/api/v1/admin/relatorio-cdr/download', { link: record.recording_reference }, recording: true)
    validate_recording!(result)
  end

  def validate_recording!(result)
    supported = %w[audio/wav audio/x-wav audio/mpeg audio/ogg audio/webm audio/mp4 audio/flac application/octet-stream]
    body = result[:body]
    raise Pabx::Error, 'INVALID_RECORDING' unless supported.include?(result[:content_type]) && known_audio?(body)

    result
  end

  def known_audio?(body)
    (body.start_with?('RIFF') && body.byteslice(8, 4) == 'WAVE') || body.start_with?('ID3', 'OggS', 'fLaC') ||
      body.start_with?("\x1A\x45\xDF\xA3".b) || (body.byteslice(4, 4) == 'ftyp') ||
      (body.bytesize >= 2 && body.getbyte(0) == 0xFF && (body.getbyte(1) & 0xE0) == 0xE0)
  end

  def authorize_recording!(record)
    raise Pabx::Error, 'HISTORY_DISABLED' unless settings.enabled?
    unless record.account_id == @integration.account_id && record.provider == Pabx::Settings::PROVIDER
      raise Pabx::Error, 'RECORDING_FORBIDDEN'
    end
    raise Pabx::Error, 'TENANT_MISMATCH' unless record.external_tenant == settings.data.fetch('expected_tenant').to_s
    raise Pabx::Error, 'RECORDING_UNAVAILABLE' unless record.has_recording?
    unless settings.value('recording_lookup', '') == 'link' && Pabx::Contract.recording_link?(record.recording_reference)
      raise Pabx::Error, 'RECORDING_MAPPING_PENDING'
    end
  end

  def monitor_queue(row, expected)
    raise Pabx::Error, 'TENANT_MISMATCH' unless row.is_a?(Hash) && row['accountcode'].to_s == expected

    name = row['name']
    raise Pabx::Error, 'INVALID_RESPONSE' unless name.is_a?(String) && name.present? && name.length <= 120

    { id: self.class.monitor_queue_id(row['id']), name: name }
  end

  private :known_audio?, :validate_recording!, :authorize_recording!, :monitor_queue
  private_class_method :queue_metrics

  def self.monitor_queue_id(value)
    return unless value.is_a?(Integer) || value.is_a?(String)
    return unless /\A[1-9][0-9]{0,14}\z/.match?(value.to_s)

    value.to_i
  end

  private

  def validate_history!(from, to, page)
    raise Pabx::Error, 'INVALID_PAGINATION' unless page.is_a?(Integer) && page.positive?

    parameter = settings.value('cdr_page_parameter', '')
    raise Pabx::Error, 'CDR_PAGINATION_PENDING' if page > 1 && parameter.blank?
    raise Pabx::Error, 'INVALID_PERIOD' unless from <= to && to - from <= 31.days

    parameter
  end

  def history_zone
    raise Pabx::Error, 'INVALID_TIME_ZONE' if settings.data.dig('cdr_fields', 'tenant') == 'cliente_id' && settings.data['cdr_timezone'].blank?

    settings.value('cdr_timezone', 'UTC')
  end

  def verified_catalog(resource)
    @client.with_verified_session do
      verify_scope!
      catalog = Pabx::BrdCatalog.new(Pabx::ScopeMapping.new(@integration))
      resource == 'queues' ? catalog.administrative_queues(@client) : catalog.fetch(@client, resource)
    end
  end

  def verified_request(...)
    @client.with_verified_session do
      verify_scope!
      @client.request(...)
    end
  end
end
