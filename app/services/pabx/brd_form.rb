# frozen_string_literal: true

class Pabx::BrdForm
  MAX_FIELD = 1024
  REPORT_TYPES = %w[all vc tf vca vcab teh ted].freeze
  DESTINATIONS = { 'R' => 'ramal', 'A' => 'audio', 'Q' => 'fila', 'U' => 'ura', 'T' => 'time' }.freeze
  attr_reader :operation, :input

  def initialize(operation, input)
    @operation = operation
    @input = input
    @values = {}
  end

  def call
    invalid! unless input.is_a?(Hash) && (input.keys - operation.fields.keys).empty?

    operation.fields.each do |key, kind|
      next if [nil, ''].include?(input[key])

      @values[key] = normalize(key, kind, input[key])
    end
    invalid! if (operation.spec.fetch('required', []) - @values.keys).any?
    validate_ranges
    validate_operation
    @values
  end

  def inspect
    '#<Pabx::BrdForm [FILTERED]>'
  end

  private

  def invalid!
    raise Pabx::Error, 'INVALID_REQUEST'
  end

  def normalize(key, kind, raw)
    return array(key, raw) if kind == 'array'
    return order(raw) if kind == 'object'
    return file(key, raw) if kind == 'file'

    invalid! unless raw.is_a?(String) || raw.is_a?(Integer) || [true, false].include?(raw)
    str = raw.to_s
    size = key == 'text' ? 4000 : MAX_FIELD
    invalid! if str.blank? || str.bytesize > size || str.match?(/[[:cntrl:]]/)
    permitted = operation.spec.dig('choices', key)
    invalid! if permitted && permitted.exclude?(str)
    typed_value(key, str, kind)
  end

  def typed_value(key, str, kind)
    case kind
    when 'identifier' then identifier(key, str)
    when 'integer' then integer(str)
    when 'number' then decimal(str)
    when 'boolean' then boolean(str)
    when 'date' then date(str)
    when 'time' then time(str)
    else str
    end
  end

  def identifier(key, str)
    if key == 'ip'
      invalid! unless str.match?(/\A[0-9a-f:.]{3,45}\z/i) && IPAddr.new(str)
    elsif key == 'name'
      invalid! unless str.match?(/\A[A-Za-z0-9_-]{1,160}\z/)
    else
      invalid! unless str.match?(/\A[1-9]\d{0,14}\z/)
    end
    str
  rescue IPAddr::InvalidAddressError
    invalid!
  end

  def integer(str)
    invalid! unless str.match?(/\A\d{1,15}\z/)
    str.to_i
  end

  def decimal(str)
    invalid! unless str.match?(/\A\d{1,12}(?:\.\d{1,6})?\z/)
    str.to_f
  end

  def boolean(str)
    invalid! unless %w[true false].include?(str)
    str == 'true'
  end

  def date(str)
    invalid! unless str.match?(/\A\d{4}-\d{2}-\d{2}\z/) && Date.iso8601(str)
    str
  rescue Date::Error
    invalid!
  end

  def time(str)
    invalid! unless str.match?(/\A(?:[01]\d|2[0-3]):[0-5]\d\z/)
    str
  end

  def array(key, raw)
    invalid! unless raw.is_a?(Array) && raw.size.between?(1, 100)
    values = raw.map { |item| normalize(key, 'string', item) }
    invalid! if values.uniq.size != values.size
    return values if key == 'perguntas'

    if key == 'semana'
      allowed = %w[C094 C095].include?(operation.id) ? (0..6) : (1..5)
      invalid! unless values.all? { |value| value.length == 1 && allowed.cover?(integer(value)) }
      return values.map(&:to_i)
    end

    values.map { |item| identifier('id', item).to_i }
  end

  def order(raw)
    invalid! unless raw.is_a?(Hash) && raw.size.between?(1, 100)
    result = raw.to_h { |k, v| [identifier('id', k.to_s), integer(v.to_s)] }
    invalid! unless result.values.uniq.size == result.size
    result
  end

  def file(key, raw)
    invalid! unless raw.is_a?(String) && raw.bytesize.between?(1, 131_072)
    if key == 'key'
      invalid! unless raw.start_with?('-----BEGIN PGP PUBLIC KEY BLOCK-----') && raw.rstrip.end_with?('-----END PGP PUBLIC KEY BLOCK-----')
      invalid! if raw.include?('PRIVATE KEY')
    else
      invalid! if raw.lines.map(&:strip).uniq.length != raw.lines.length
      invalid! unless raw.lines.size.between?(1, 500) && raw.lines.all? { |line| line.strip.match?(/\A\+?\d{7,16}\z/) }
    end
    raw
  end

  def validate_ranges
    [%w[di df], %w[datainicial datafinal], %w[dataInicial dataFinal], %w[horainicial horafinal]].each do |keys|
      from, to = @values.values_at(*keys)
      invalid! if from && to && from > to && keys.first != 'horainicial'
    end
    invalid! if @values['email'] && !@values['email'].match?(/\A[^@\s]+@[^@\s]+\.[^@\s]+\z/)
    invalid! if @values.key?('paginacao') && !@values['paginacao'].to_i.between?(1, 100)
    invalid! if @values.key?('password_confirmation') && @values['password'] != @values['password_confirmation']
    invalid! if @values['password'] && @values['password'].length < 8
    invalid! if @values['mensagem'] && @values['mensagem'].length > 160
  end

  def validate_operation
    case operation.id
    when 'A005' then invalid! unless @values['code'].match?(/\A\d{6}\z/)
    when 'A044', 'A045' then site
    when 'C076' then batch
    when 'C084' then invalid! if @values['web'] == 'N' && @values['password']
    when 'C090', 'C091', 'C094', 'C095', 'C100', 'C102' then schedule
    when 'C105' then invalid! if (Date.iso8601(@values['datafinal']) - Date.iso8601(@values['datainicial'])).to_i >= 90
    when 'C109' then invalid! unless REPORT_TYPES.include?(@values['r_tp'])
    when 'C016', 'C017', 'C117' then invalid! unless @values['numero'].match?(/\A\+?\d{7,16}\z/)
    when 'C116' then numbers!(@values['numero'])
    when 'C070', 'C071' then pin
    when 'C062', 'C063' then invalid! unless @values['funcionalidade'].match?(/\A\d{1,15}\z/)
    when 'C118' then sms
    when 'C108', 'C111', 'C115' then compact_link
    when 'C110', 'C114' then invalid! unless Pabx::Contract.recording_link?(@values['link'])
    when 'C054', 'C055' then safe_file
    end
  end

  def site
    invalid! unless @values['arquivo'].match?(/\A[a-z0-9_-]{1,80}\.json\z/i)
    invalid! unless @values['favicon'].match?(/\A[a-z0-9_-]{1,80}\.(?:ico|png)\z/i)
    invalid! unless integer(@values['sipPort']).between?(1, 65_535)
  end

  def safe_file
    filename = @values['arquive']
    invalid! if filename && !filename.match?(/\A[a-z0-9_-]{1,120}(?:\.(?:mp3|wav))?\z/i)
  end

  def compact_link
    links = @values.values_at('nome', 'name').compact
    invalid! unless links.one? && links.first.match?(/\A[\w-]{1,160}\z/)
  end

  def batch
    initial, count, area = @values.values_at('inicial', 'qtde', 'ddd')
    invalid! unless initial.match?(/\A\d{3,4}\z/) && count.between?(1, 100) && area.match?(/\A[1-9]\d\z/) && area.to_i >= 11
    last = initial.to_i + count - 1
    invalid! if last > 9999 || (@values['final'] && @values['final'] != last.to_s.rjust(initial.length, '0'))
  end

  def sms
    return invalid! if @values.key?('numeros') == @values.key?('arquivo')
    return invalid! if @values['type'] == 'csv' && !@values.key?('arquivo')
    return if @values['type'] == 'csv'

    numbers!(@values.fetch('numeros', ''))
  end

  def pin
    invalid! unless @values['pinDesc'].match?(/\A[A-Za-z0-9 ]{1,120}\z/) && @values['pinCode'].match?(/\A\d{1,6}\z/)
  end

  def numbers!(value)
    numbers = value.split(',', -1)
    invalid! unless numbers.size.between?(1, 100) && numbers.uniq == numbers && numbers.all? { |n| n.match?(/\A\+?\d{7,16}\z/) }
  end

  def schedule
    %w[destino destino_out].each do |group|
      next unless @values.key?(group)

      key = "#{group}_#{DESTINATIONS.fetch(@values[group])}"
      identifier('id', @values[key].to_s)
      invalid! if DESTINATIONS.values.any? { |type| @values.key?("#{group}_#{type}") && "#{group}_#{type}" != key }
      invalid! if @values[group] == 'T' && operation.id == 'C091' && @values[key].to_s == @values['id']
    end
    %w[semana sabado domingo].zip(['', '_saturday', '_sunday']).each do |day, suffix|
      interval(day, suffix)
    end
  end

  def interval(day, suffix)
    start, finish, pause, resume = %w[hour_ini hour_fin break_ini break_fin].map { |field| @values[field + suffix] }
    return if [start, finish, pause, resume, @values[day]].compact.empty?

    invalid! unless @values[day] && start && finish && start < finish
    invalid! if (pause || resume) && !(pause && resume && start <= pause && pause < resume && resume <= finish)
  end
end
