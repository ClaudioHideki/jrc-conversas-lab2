# frozen_string_literal: true

# Only fields needed for a manual catalog review may leave the provider client.
class Pabx::BrdCatalog
  RESOURCES = {
    'queues' => ['/api/v1/admin/dashboard-queue', 'queues', 'name'],
    'extensions' => ['/api/v1/admin/ramais', 'ramais', 'alias'],
    'numbers' => ['/api/v1/dids', nil, 'did'],
    'ivr' => ['/api/v1/admin/uras', nil, 'nome'],
    'audio' => ['/api/v1/admin/audios', nil, 'alias'],
    'hours' => ['/api/v1/admin/expediente', nil, 'nome']
  }.freeze

  def initialize(mapping)
    @mapping = mapping
  end

  def validated_pairs(client, resource)
    path, collection, field = RESOURCES.fetch(resource)
    data = client.request(:get, path)
    rows = collection ? extract(data, collection) : data
    raise Pabx::Error, 'INVALID_RESPONSE' unless rows.is_a?(Array)

    items = rows.map { |row| item(row, resource, field) }
    raise Pabx::Error, 'INVALID_RESPONSE' unless items.uniq { |entry| entry[:id] }.size == items.size
    [items, rows]
  end

  def fetch(client, resource, page: nil, excluded: [])
    items, rows = validated_pairs(client, resource)
    return items unless page

    visible = items.zip(rows).reject { |item, _| excluded.include?(item[:id]) }.sort_by { |item, _| item[:id].to_i }
    limit = resource == 'hours' ? 4 : 50
    selected = visible.slice((page - 1) * limit, limit) || []
    reader = Pabx::BrdDetails.new(client, method(:verify!))
    { ids: items.pluck(:id), pages: (visible.size.to_f / limit).ceil,
      rows: selected.map { |item, row| reader.project(resource, item, row) } }
  end

  private

  def extract(data, key)
    raise Pabx::Error, 'INVALID_RESPONSE' unless data.is_a?(Hash)
    raise Pabx::Error, 'INVALID_RESPONSE' if (key == 'queues' || data.key?('status')) && ![true, 1, '1', 'ok', 'success'].include?(data['status'])

    verify!(data) if data.key?('accountcode')
    data[key]
  end

  def verify!(row)
    code = row['accountcode']
    valid = (code.is_a?(String) || code.is_a?(Integer)) && code.to_s.match?(/\A[0-9A-Za-z_-]{1,64}\z/)
    raise Pabx::Error, 'TENANT_MISMATCH' unless valid && @mapping.matches?(code)
  end

  def item(row, resource, field)
    raise Pabx::Error, 'INVALID_RESPONSE' unless row.is_a?(Hash)

    verify!(row) if row.key?('accountcode') || %w[queues ivr hours].include?(resource)
    id = row['id'].to_s
    name = row[field]
    valid = id.match?(/\A[1-9][0-9]{0,14}\z/) && name.is_a?(String) && name.strip.length.between?(1, 120)
    raise Pabx::Error, 'INVALID_RESPONSE' unless valid && !name.match?(/[[:cntrl:]]/)

    { id: id, name: resource == 'numbers' ? masked_number(name) : name.strip }
  end

  def masked_number(value)
    digits = value.gsub(/[^0-9]/, '')
    raise Pabx::Error, 'INVALID_RESPONSE' unless digits.length.between?(5, 20)

    "•••• #{digits.last(4)}"
  end
end
