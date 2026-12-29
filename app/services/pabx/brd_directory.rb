# frozen_string_literal: true

# Read-only, independent namespaces. In particular, /times is not /expediente.
class Pabx::BrdDirectory < Pabx::BrdPages
  SOURCES = {
    'queues' => ['filas', %w[filas queues data]],
    'times' => ['times', %w[times horarios regras data]],
    'custom_groups' => ['grupos-customizados', %w[grupos grupos_customizados groups data]]
  }.freeze
  OPTIONAL_ERRORS = %w[FORBIDDEN NOT_FOUND INVALID_REQUEST PROVIDER_ERROR UNAVAILABLE TIMEOUT RATE_LIMITED].freeze

  def initialize(client, mapping, resource)
    @mapping = mapping
    @resource = resource
    path, @wrappers = SOURCES.fetch(resource)
    super(client, "/api/v1/admin/#{path}", method(:verify!))
  end

  def enrich(queues)
    admin = indexed
    queues.map do |item|
      details = admin[item[:id]]
      next item unless details

      item.merge(technical_name: item[:name], name: details[:name] || item[:name], number: details[:number]).compact
    end
  rescue Pabx::Error => e
    raise unless OPTIONAL_ERRORS.include?(e.code)

    queues
  end

  def routes
    { state: 'ok', items: indexed.values }
  rescue Pabx::Error => e
    raise unless OPTIONAL_ERRORS.include?(e.code) || e.code == 'INVALID_RESPONSE'

    { state: e.code == 'INVALID_RESPONSE' ? 'invalid' : 'unavailable', items: [] }
  end

  private

  def indexed
    result = {}
    each do |row, _|
      id = row.fetch(:id)
      invalid! if result.key?(id)

      result[id] = row.except('accountcode')
    end
    result
  end

  def verify!(row)
    raise Pabx::Error, 'TENANT_MISMATCH' unless Pabx::ScopeMapping.identifier?(row['accountcode']) && @mapping.matches?(row['accountcode'])
  end

  def envelope(data)
    Pabx::BrdProjection.new(@mapping).call(data)
    return data if data.is_a?(Array)

    verify_status!(data)
    reject_errors!(data)
    return data if %w[current_page last_page per_page total].any? { |key| data.key?(key) }

    values = data.slice(*@wrappers).values
    invalid! unless values.size == 1 && (values.first.is_a?(Array) || values.first.is_a?(Hash))

    values.first
  end

  def project(row)
    invalid! unless row.is_a?(Hash) && row['id'].to_s.match?(/\A[1-9]\d{0,14}\z/)

    verify!(row) if row.key?('accountcode') || @resource != 'queues'
    item = row.slice('accountcode').merge(id: row['id'].to_s)
    return item.merge(queue_fields(row)) if @resource == 'queues'

    item.merge(name: route_name(row))
  end

  def route_name(row)
    name = row[@resource == 'times' ? 'nome' : 'name']
    invalid! unless name.is_a?(String) && name.strip.length.between?(1, 120) && !name.match?(/[[:cntrl:]]/)

    name.strip
  end

  def queue_fields(row)
    number = row['qId'].to_s[/\A\d{1,20}\z/]
    description = row['descricao']
    return { number: number } unless description.is_a?(String) && description.length <= 500

    name = description.sub(%r{\s*\([+\d ()/.-]+\)\s*\z}, '').strip
    name = nil if name.blank? || name.length > 120 || name.match?(%r{[[:cntrl:]@]|://|token|senha|secret|password|(?:\d[+ .()/-]*){7}}i)
    { name: name, number: number }
  end
end
