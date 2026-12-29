# frozen_string_literal: true

# Route templates and encodings are fixed server-side. Callers can never supply
# a provider URL, HTTP method, file path, arbitrary headers or an access token.
class Pabx::BrdTransport
  attr_reader :operation, :verb, :path, :values

  def initialize(operation, input)
    @operation = operation
    spec = operation.spec
    @values = operation.prepare(input)
    @verb = spec.fetch('method').downcase.to_sym
    @path = spec.fetch('path').gsub(/\{(\w+)\}/) { @values.fetch(Regexp.last_match(1)) }
    query = @values.slice(*spec.fetch('query', []))
    @path += "?#{URI.encode_www_form(query)}" if query.any?
    @body = @values.except(*operation.identifiers, *query.keys)
  end

  def page(number)
    valid = operation.spec['mode'] == 'read' && number.is_a?(Integer) && number.between?(2, 500)
    raise Pabx::Error, 'INVALID_REQUEST' unless valid

    copy = self.class.new(operation, @values)
    copy.path << (copy.path.include?('?') ? '&' : '?') << "page=#{number}"
    copy
  end

  def encode(headers)
    return if @body.empty?
    return @body.to_json unless operation.spec['multipart']

    boundary = "brd#{SecureRandom.hex(24)}"
    headers['Content-Type'] = "multipart/form-data; boundary=#{boundary}"
    files = { 'key' => 'public.key', 'arquivo' => 'numbers.csv' }
    chunks = @body.map do |name, value|
      file = files[name]
      part = %(Content-Disposition: form-data; name="#{name}")
      part += %(; filename="#{file}"\r\nContent-Type: application/octet-stream) if file
      "--#{boundary}\r\n#{part}\r\n\r\n#{value}\r\n"
    end
    chunks.join + "--#{boundary}--\r\n"
  end

  def media?
    %w[C010 C108 C110 C111 C114 C115].include?(operation.id)
  end

  def inspect
    '#<Pabx::BrdTransport [FILTERED]>'
  end
end
