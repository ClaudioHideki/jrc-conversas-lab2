# frozen_string_literal: true

# Only project documented configuration. No SIP secrets, file paths, media,
# forwarding numbers or executable dial strings cross this boundary.
class Pabx::BrdDetails
  ROUTE_NAMES = {
    'Q' => %w[QUEUE FILA GRUPODERAMAIS], 'R' => %w[SIP RAMAL], 'U' => %w[URA],
    'F' => %w[FUNCAOINTERNA FUCAOINTERNA], 'H' => %w[HORARIO REGRASDEHORARIO REGRADEHORARIO]
  }.freeze
  DAYS = %w[semana sabado domingo].freeze

  def initialize(client, verifier)
    @client = client
    @verify = verifier
  end

  def project(resource, item, row)
    fields = case resource
             when 'extensions' then extension(row)
             when 'numbers' then number(row)
             when 'audio' then { kind: text(row['type']) }
             when 'ivr' then ivr(row)
             when 'hours' then schedule(item)
             else invalid!
             end
    fields[:deletable] = false if deletion_restricted?(resource, row)
    item.merge(fields.compact)
  end

  private

  def deletion_restricted?(resource, row)
    return false unless %w[numbers ivr].include?(resource)

    !row.key?('accountcode') || (row.key?('can_delete') && [true, 1, '1'].exclude?(row['can_delete']))
  end

  def invalid!
    raise Pabx::Error, 'INVALID_RESPONSE'
  end

  def object(value)
    invalid! unless value.is_a?(Hash)
    @verify.call(value) if value.key?('accountcode')
    value
  end

  def text(value)
    return if value.nil?

    invalid! unless value.is_a?(String) && value.size <= 120 && !value.match?(/[[:cntrl:]]/)
    value.strip.presence
  end

  def numeric(value)
    return if value.nil?

    invalid! unless value.to_s.match?(/\A[0-9]{1,15}\z/)
    value.to_s
  end

  # These fields are optional on legacy providers. Omit unknown values;
  # never persist a raw SIP config or return it to the browser.
  def extension(row)
    result = { label: text(row['alias_name']) }
    result[:area] = row['ddd'].to_s if row['ddd'].to_s.match?(/\A[0-9]{2}\z/)
    result[:trunk] = row['tronco'].to_s if row['tronco'].to_s.match?(/\A[1-9]\d{0,14}\z/)
    result[:caller_hint] = "•••• #{row['identify'][-4..]}" if row['identify'].is_a?(String) && row['identify'].match?(/\A\d{7,15}\z/)
    result[:recording] = row['gravacao'] if %w[Y N].include?(row['gravacao'])
    result[:forwarding] = row['sigame'] if %w[0 C R Q E].include?(row['sigame'])
    %w[bloqfixo bloqcel bloqinterno].each do |key|
      result[key.to_sym] = row[key].to_s if %w[0 1].include?(row[key].to_s)
    end
    result
  end

  def number(row)
    invalid! unless row['did'].match?(/\A\+?[0-9 ()-]+\z/)

    record = { did: row['did'].delete(' ()-'), via: text(row['via']) }
    state = row['status'].to_s.downcase
    record[:status_code] = state if %w[active inactive paused].include?(state)
    category = row['tipo'].to_s.downcase
    record[:category] = category if %w[fixo movel móvel 0800 4004].include?(category)
    label = row['obs']
    if label.is_a?(String) && label.size <= 80 && !label.match?(/[[:cntrl:]]/) && label.count('0-9') < 7
      record[:description] = label.strip.presence
    end
    legacy_route(record, row)
    forward_route(record, row) if row['forward_alias'].present?
    record
  end

  def legacy_route(record, row)
    field = { 'R' => 'ramais', 'Q' => 'filas', 'U' => 'uras', 'A' => 'audios', 'T' => 'times', 'P' => 'regras' }[row['did_destino']]
    record[:route_kind] = row['did_destino'] if field
    return unless field && row[field].to_s.match?(/\A[1-9]\d{0,14}\z/)

    record[:route_code] = row['did_destino']
    record[:route_ref] = row[field].to_s
  end

  def forward_route(record, row)
    ref = row['forward_alias'].to_s
    code = row['via']
    consistent = !row['did_destino'] || [record[:route_code], record[:route_ref]] == [code, ref]
    # A bare T/P via describes the route, not which schedule owns it.
    verified = code == 'R' || (row['did_destino'] && record[:route_ref])
    if verified && ref.match?(/\A[1-9]\d{0,14}\z/) && consistent
      record[:route_code] = code
      record[:route_ref] = ref
    else
      record.except!(:route_code, :route_ref)
      record[:unconfirmed] = true
    end
  end

  def ivr(row)
    options = row.fetch('opcoes', [])
    invalid! unless options.is_a?(Array) && options.size <= 100
    audio_id = menu_audio(row)

    routes = options.map { |option| route(object(option)) }.sort_by { |entry| entry[:key] }
    invalid! unless routes.pluck(:key).uniq.size == routes.size

    { audio_id: audio_id, audio_label: text(row.dig('audio', 'alias')),
      timeout: numeric(row['timeout']), repeat: numeric(row['repeticao']), ddr: numeric(row['ddr']),
      options: routes }
  end

  def menu_audio(row)
    audio = object(row['audio']) if row['audio']
    audio_id = numeric(row['audio_id'])
    invalid! if audio&.key?('id') && audio_id && audio_id != numeric(audio['id'])

    audio_id || numeric(audio&.fetch('id', nil))
  end

  def route(option)
    key = option['opcao'].to_s
    invalid! unless key.match?(/\A[0-9*#]{1,12}\z/)
    destination = option['destino'].nil? ? {} : object(option['destino'])
    code = text(option['redir']) || text(option['via'])
    type = text(destination['tipo'])
    route = { key: key, redirect: code, type: type, id: numeric(destination['id']) }.compact
    route[:unconfirmed] = true if conflict?(option, type, code) || (code == 'F' && option['forward_num'] != 'hangup')
    route
  end

  def conflict?(option, type, code)
    [type, text(option['via'])].compact.any? do |kind|
      token = kind.upcase.tr('ÁÇÃÕ', 'ACAO').delete(' _-')
      code != token && ROUTE_NAMES.fetch(code, []).exclude?(token)
    end
  end

  def schedule(item)
    result = object(@client.request(:get, "/api/v1/admin/expediente/#{item.fetch(:id)}"))
    invalid! unless result['success'] == true

    data = object(result['data'])
    group = object(data['grupo'])
    invalid! unless numeric(group['id']) == item[:id] && text(group['nome']) == item[:name] && DAYS.all? { |day| data.key?(day) }

    { periods: DAYS.filter_map { |day| period(object(data[day])) unless data[day].nil? } }
  end

  def period(row)
    days = text(row['dias'])
    invalid! unless days&.match?(/\A[0-7](?:,[0-7]){0,6}\z/)
    start_time, end_time = row.values_at('hour_ini', 'hour_fin')
    [start_time, end_time].each do |time|
      invalid! unless time.is_a?(String) && time.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d\z/)
    end
    { days: days, start: start_time, end: end_time }
  end
end
