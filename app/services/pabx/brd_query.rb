# frozen_string_literal: true

# Reuse the domain-specific readers, including their per-row identity checks.
# Generic result sets accept only numeric, consistent pages on the same path.
class Pabx::BrdQuery
  PAGE_FIELDS = %w[current_page last_page per_page total data].freeze

  def initialize(client, mapping, command, result: nil)
    @client = client
    @mapping = mapping
    @command = command
    @result = result || Pabx::BrdResult.new(mapping, command)
  end

  def call
    raise Pabx::Error, 'INVALID_REQUEST' if @command.operation.writing?

    key = Pabx::BrdCatalog::RESOURCES.find { |_, row| row.first == @command.path }&.first
    return catalog(key) if key || @command.operation.id == 'C036'

    first = @client.perform_operation(@command)
    page = pagination(first)
    return @result.call(first) unless page

    collect_pages(first, page)
  end

  private

  def collect_pages(first, page)
    @seen = Set.new
    @metadata = metadata(page)
    rows = extract(first, page, 1)
    2.upto(@metadata.first) do |number|
      response = @client.perform_operation(@command.page(number))
      rows.concat(extract(response, pagination(response), number))
      invalid! if rows.size > 25_000
    end
    { rows: rows }
  end

  def catalog(key)
    reader = Pabx::BrdCatalog.new(@mapping)
    items = key ? reader.fetch(@client, key) : reader.administrative_queues(@client)
    @result.call(items.map(&:deep_stringify_keys))
  end

  def invalid!
    raise Pabx::Error, 'INVALID_RESPONSE'
  end

  def pagination(response)
    return unless response.is_a?(Hash)

    candidates = [response, *response.values.grep(Hash)].select do |obj|
      obj.key?('current_page') || obj.key?('last_page')
    end
    invalid! if candidates.size > 1
    resolve_page(response, candidates.first)
  end

  def resolve_page(response, page)
    return unless page
    return page unless page.equal?(response['meta'])

    invalid! if page.key?('data')
    page.merge('data' => response['data'])
  end

  def metadata(page)
    validate_page!(page)
    last, size, total = page.values_at('last_page', 'per_page', 'total')
    invalid! unless [last, size, total].all?(Integer) && size.positive? && total.between?(0, 25_000)
    invalid! unless last.between?(1, 500) && last == [1, (total + size - 1) / size].max
    [last, size, total]
  end

  def validate_page!(page)
    invalid! unless page && (PAGE_FIELDS - page.keys).empty?
  end

  def extract(response, page, number)
    invalid! unless metadata(page) == @metadata && page['current_page'] == number
    _, size, total = @metadata
    items = page['data']
    invalid! unless items.is_a?(Array) && items.size == [size, total - ((number - 1) * size)].min

    @result.call(response)
    items.each { |row| validate_identity!(row) }
    @result.call(items).fetch(:rows)
  end

  def validate_identity!(row)
    invalid! unless row.is_a?(Hash)
    invalid! if row.key?('id') && (row['id'].blank? || !@seen.add?(row['id'].to_s))
  end
end
