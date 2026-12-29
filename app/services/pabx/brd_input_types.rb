# frozen_string_literal: true

module Pabx::BrdInputTypes
  MAX_FIELD = 1024

  private

  def normalize(key, kind, raw)
    return array(key, raw) if kind == 'array'
    return order(raw) if kind == 'object'
    return file(key, raw) if kind == 'file'

    str = scalar(key, raw)
    invalid! if operation.spec.dig('choices', key)&.exclude?(str)
    typed_value(key, str, kind)
  end

  def scalar(key, raw)
    invalid! unless raw.is_a?(String) || raw.is_a?(Integer) || [true, false].include?(raw)
    str = raw.to_s
    size = key == 'text' ? 4000 : MAX_FIELD
    invalid! if str.blank? || str.bytesize > size || str.match?(/[[:cntrl:]]/)
    str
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
      ip_address!(str)
    elsif key == 'name'
      invalid! unless str.match?(/\A[A-Za-z0-9_-]{1,160}\z/)
    else
      invalid! unless str.match?(/\A[1-9]\d{0,14}\z/)
    end
    str
  end

  def ip_address!(str)
    invalid! unless str.match?(/\A[0-9a-f:.]{3,45}\z/i) && IPAddr.new(str)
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

    return weekdays(values) if key == 'semana'

    values.map { |item| identifier('id', item).to_i }
  end

  def weekdays(values)
    allowed = %w[C094 C095].include?(operation.id) ? (0..6) : (1..5)
    invalid! unless values.all? { |value| value.length == 1 && allowed.cover?(integer(value)) }
    values.map(&:to_i)
  end

  def order(raw)
    invalid! unless raw.is_a?(Hash) && raw.size.between?(1, 100)
    result = raw.to_h { |k, v| [identifier('id', k.to_s), integer(v.to_s)] }
    invalid! unless result.values.uniq.size == result.size
    result
  end

  def file(key, raw)
    invalid! unless raw.is_a?(String) && raw.bytesize.between?(1, 131_072)
    key == 'key' ? public_key!(raw) : phone_list!(raw)
    raw
  end

  def public_key!(raw)
    invalid! unless raw.start_with?('-----BEGIN PGP PUBLIC KEY BLOCK-----') && raw.rstrip.end_with?('-----END PGP PUBLIC KEY BLOCK-----')
    invalid! if raw.include?('PRIVATE KEY')
  end

  def phone_list!(raw)
    invalid! if raw.lines.map(&:strip).uniq.length != raw.lines.length
    invalid! unless raw.lines.size.between?(1, 500) && raw.lines.all? { |line| line.strip.match?(/\A\+?\d{7,16}\z/) }
  end
end
