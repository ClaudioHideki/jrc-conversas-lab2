class Pabx::Contract
  DIRECTIONS = { 'entrada' => 'inbound', 'saída' => 'outbound', 'saida' => 'outbound', 'interna' => 'local',
                 'IN' => 'inbound', 'OUT' => 'outbound', 'INTRA' => 'local', 'API' => 'api' }.freeze
  STATUSES = { 'atendida' => 'answered', 'não atendida' => 'unanswered', 'perdida' => 'unanswered', 'ocupada' => 'busy',
               'ANSWERED' => 'answered', 'NO ANSWER' => 'unanswered', 'BUSY' => 'busy', 'CONGESTION' => 'congestion' }.freeze

  def self.at(payload, path)
    path.to_s.split('.').reduce(payload) { |value, key| value.is_a?(Hash) ? value[key] : nil }
  end

  def self.recording_link?(value)
    value.is_a?(String) && value.bytesize <= 1024 && !value.include?('..') &&
      %r{\A/var/spool/asterisk/monitor/(?:[0-9A-Za-z_-]+/)*[0-9A-Za-z_.-]+\z}.match?(value)
  end

  def initialize(settings)
    @settings = settings
    @fields = settings.data.fetch('cdr_fields', {})
  end

  def page(payload)
    raise Pabx::Error, 'INVALID_RESPONSE' unless payload.is_a?(Hash)

    total = self.class.at(payload, @settings.value('cdr_total_path', 'data.total'))
    nested_total = self.class.at(payload, 'resultado.total')
    total = nested_total if total.nil? && @settings.value('cdr_total_path', 'data.total') == 'data.total'
    raise Pabx::Error, 'INVALID_PAGINATION' unless nested_total.nil? || nested_total.eql?(total)
    raise Pabx::Error, 'INVALID_RESPONSE' if payload['error'].present? || payload['errors'].present?
    %w[status success].each do |key|
      raise Pabx::Error, 'INVALID_RESPONSE' if payload.key?(key) && Pabx::BrdPages::SUCCESS.exclude?(payload[key])
    end
    raise Pabx::Error, 'INVALID_PAGINATION' unless total.is_a?(Integer) && total >= 0
    rows = self.class.at(payload, @settings.value('cdr_rows_path', 'resultado.data'))
    last = self.class.at(payload, 'resultado.last_page')
    current = self.class.at(payload, 'resultado.current_page')
    if !last.nil?
      valid = last.is_a?(Integer) && last.positive? && current.is_a?(Integer) && current.between?(1, last)
      raise Pabx::Error, 'INVALID_PAGINATION' unless valid && (total.positive? || last == 1) && rows.is_a?(Array)
    end
    if total.zero? && (rows.nil? || rows == [])
      raise Pabx::Error, 'INVALID_PAGINATION' unless current.nil? || current.eql?(1)

      return { total: 0, rows: [] }
    end
    raise Pabx::Error, 'CDR_MAPPING_PENDING' unless rows.is_a?(Array) && mapped?

    raise Pabx::Error, 'INVALID_PAGINATION' if rows.size > total
    current_page = self.class.at(payload, 'resultado.current_page')
    if current_page && (!current_page.is_a?(Integer) || current_page < 1)
      raise Pabx::Error, 'INVALID_PAGINATION'
    end
    { total: total, rows: rows.map { |row| normalize(row) }, current_page: current_page }.tap { |result| result[:last_page] = last if last }
  end

  def normalize(row)
    raise Pabx::Error, 'INVALID_RESPONSE' unless row.is_a?(Hash)
    customer = @fields['tenant'] == 'cliente_id'
    mapping = Pabx::ScopeMapping.new(@settings.integration)
    raise Pabx::Error, 'TENANT_MISMATCH' unless mapping.cdr_matches?(read(row, 'tenant'), customer: customer)
    raise Pabx::Error, 'TENANT_MISMATCH' if row.key?('accountcode') && !mapping.matches?(row['accountcode'])
    raise Pabx::Error, 'TENANT_MISMATCH' if row.key?('cliente_id') && !customer

    unique_id = read(row, 'unique_id').to_s
    raise Pabx::Error, 'INVALID_CDR_ID' unless /\A[0-9A-Za-z_.:-]{1,255}\z/.match?(unique_id)
    if @fields['segment_id']
      segment = read(row, 'segment_id').to_s
      raise Pabx::Error, 'INVALID_CDR_ID' unless /\A[0-9A-Za-z_.:-]{1,255}\z/.match?(segment)

      unique_id = 'segment:' + Digest::SHA256.hexdigest([unique_id, segment].to_json)
    end
    direction = translate(DIRECTIONS, read(row, 'direction'))
    field = @fields['extension'] ? 'extension' : "#{direction}_extension"
    extension = read(row, field).to_s
    tenant = @settings.data.fetch('expected_tenant').to_s
    if @settings.value('cdr_extension_identity', 'plain') == 'tenant_prefix'
      raise Pabx::Error, 'INVALID_EXTENSION' unless extension.start_with?(tenant)
      extension = extension.delete_prefix(tenant)
    end
    raise Pabx::Error, 'INVALID_EXTENSION' unless /\A[0-9]{1,20}\z/.match?(extension)

    identity = { external_unique_id: unique_id, extension: extension, caller: party(read(row, 'caller')), callee: party(read(row, 'callee')) }
    identity[:report_did] = party(read(row, 'did')) if @fields['did']
    queue = read(row, 'queue_id').to_s
    identity[:report_queue] = queue.presence if @fields['queue_id'] && queue.match?(/\A[1-9]\d{0,14}\z/)
    identity.merge(timing(row)).merge(outcome(row))
  end

  private

  def mapped?
    @fields.values_at('unique_id', 'tenant', 'started_at').all?(&:present?) &&
      @fields.values_at('extension', 'inbound_extension', 'outbound_extension', 'local_extension').any?(&:present?)
  end

  def translate(dictionary, value)
    return 'unknown' unless value.is_a?(String)

    dictionary[value.upcase] || dictionary[value.downcase] || 'unknown'
  end

  def read(row, key)
    self.class.at(row, @fields[key]) if @fields[key]
  end

  def party(value)
    value.to_s[/\A\+?[0-9]{1,32}\z/] if value
  end

  def timing(row)
    raw = read(row, 'started_at')
    started = Time.iso8601(raw) if raw.is_a?(String) && /(?:Z|[+-][0-9]{2}:[0-9]{2})\z/.match?(raw)
    started ||= local_time(raw) if raw.is_a?(String) && /\A\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\z/.match?(raw)
    raise Pabx::Error, 'INVALID_CDR_TIME' unless started

    { started_at: started, duration_seconds: duration(row, 'duration_seconds'), answered_seconds: duration(row, 'answered_seconds') }
  rescue ArgumentError
    raise Pabx::Error, 'INVALID_CDR_TIME', cause: nil
  end

  def local_time(raw)
    zone = @settings.data['cdr_timezone']
    raise Pabx::Error, 'INVALID_TIME_ZONE' unless zone.present? && ActiveSupport::TimeZone[zone]

    wall = Time.strptime(raw + ' UTC', '%Y-%m-%d %H:%M:%S %Z')
    return unless wall.strftime('%Y-%m-%d %H:%M:%S') == raw

    periods = ActiveSupport::TimeZone[zone].tzinfo.periods_for_local(wall)
    wall.utc - periods.first.utc_total_offset if periods.one?
  end

  def duration(row, key)
    if %w[tempo_atendimento tempo_total].include?(@fields[key])
      return unless @settings.data['cdr_seconds_confirmed'] == true
      return unless @fields[key] == (key == 'duration_seconds' ? 'tempo_total' : 'tempo_atendimento')
    end
    value = read(row, key)
    return if value.nil?
    raise Pabx::Error, 'INVALID_DURATION' unless value.is_a?(Integer) && value >= 0

    value
  end

  def outcome(row)
    reference = read(row, 'recording_reference')
    safe_reference = reference.to_s if reference.is_a?(String) && /\A[0-9A-Za-z_.:-]{1,255}\z/.match?(reference) && !reference.include?('..')
    if @settings.value('recording_lookup', '') == 'link'
      safe_reference = self.class.recording_link?(reference) ? reference : nil
    end
    present = read(row, 'has_recording') == 'S'
    if @fields['recording_reference'] == 'arquivo_audio'
      present ||= safe_reference.present?
      # The new file field is not a homologated retrieval key.
      safe_reference = nil
    end
    { direction: translate(DIRECTIONS, read(row, 'direction')), status: translate(STATUSES, read(row, 'status')),
      has_recording: present, recording_reference: safe_reference }
  end
end
