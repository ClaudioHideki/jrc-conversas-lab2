# frozen_string_literal: true

# Only project documented configuration. No SIP secrets, file paths, media,
# forwarding numbers or executable dial strings cross this boundary.
class Pabx::BrdDetails
  DAYS = %w[semana sabado domingo].freeze

  def initialize(client, verifier)
    @client = client
    @verify = verifier
  end

  def project(resource, item, row)
    fields = case resource
             when 'extensions' then { label: text(row['alias_name']) }
             when 'numbers' then number(row)
             when 'audio' then { kind: text(row['type']) }
             when 'ivr' then ivr(row)
             when 'hours' then schedule(item)
             else invalid!
             end
    item.merge(fields.compact)
  end

  private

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

  def number(row)
    invalid! unless row['did'].match?(/\A\+?[0-9 ()-]+\z/)

    { did: row['did'].delete(' ()-'), via: text(row['via']) }
  end

  def ivr(row)
    options = row.fetch('opcoes', [])
    invalid! unless options.is_a?(Array) && options.size <= 100
    audio = object(row['audio']) if row['audio']
    audio_id = numeric(row['audio_id'])
    invalid! if audio && audio_id && audio_id != numeric(audio['id'])

    { audio_id: audio_id, timeout: numeric(row['timeout']), repeat: numeric(row['repeticao']), ddr: numeric(row['ddr']),
      options: options.map { |option| route(object(option)) }.sort_by { |entry| entry[:key] } }
  end

  def route(option)
    key = option['opcao'].to_s
    invalid! unless key.match?(/\A[0-9*#]{1,12}\z/)
    destination = option['destino'].nil? ? {} : object(option['destino'])
    { key: key, redirect: text(option['redir']), type: text(destination['tipo']), id: numeric(destination['id']) }.compact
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
