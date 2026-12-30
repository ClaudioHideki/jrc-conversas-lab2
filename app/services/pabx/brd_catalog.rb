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
    return extension_pairs(client, path, field) if resource == 'extensions'

    rows = if collection
             extract(client.request(:get, path), collection)
           else
             resource_rows(client, path, resource)
           end
    raise Pabx::Error, 'INVALID_RESPONSE' unless rows.is_a?(Array)

    items = rows.map { |row| item(row, resource, field) }
    raise Pabx::Error, 'INVALID_RESPONSE' unless items.uniq { |entry| entry[:id] }.size == items.size

    [items, rows]
  end

  def number_by_id(client, id)
    items, rows = validated_pairs(client, 'numbers')
    index = items.index { |item| item[:id] == id }
    return unless index

    row = rows.fetch(index)
    return unless rows.one? { |candidate| candidate['did'].delete(' ()-') == row['did'].delete(' ()-') }

    Pabx::BrdDetails.new(client, method(:verify!)).project('numbers', items.fetch(index), row)
  end

  def administrative_queues(client)
    resource_rows(client, '/api/v1/admin/filas', 'queues').map do |row|
      name = row['name'].to_s
      raise Pabx::Error, 'INVALID_RESPONSE' unless valid_name?(name)

      { id: row['id'].to_s, name: name, number: row['qId'].to_s[/\A\d{1,20}\z/] }.compact
    end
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

  def resource_rows(client, path, resource)
    rows = []
    seen = Set.new
    Pabx::BrdResourcePages.new(client, path, method(:verify!), resource).each do |row, paginated|
      id = row['id'].to_s
      raise Pabx::Error, 'INVALID_RESPONSE' unless id.match?(/\A[1-9]\d{0,14}\z/) && seen.add?(id)

      row[:paginated] = true if paginated && resource == 'queues'
      normalize_did(row, paginated) if resource == 'numbers'
      rows << row
    end
    rows
  end

  def normalize_did(row, paginated)
    number = row['did'] || row['alias']
    raise Pabx::Error, 'INVALID_RESPONSE' if paginated && row.values_at('did', 'alias').compact.uniq.size > 1
    raise Pabx::Error, 'INVALID_RESPONSE' unless number.is_a?(String) && number.match?(/\A\+?[0-9 ()-]+\z/)

    row['did'] = number
  end

  def extension_pairs(client, path, field)
    seen = Set.new
    items = []
    rows = []
    Pabx::BrdExtensionPages.new(client, path, method(:verify!)).each do |row, paginated|
      entry = item(row, 'extensions', field)
      raise Pabx::Error, 'INVALID_RESPONSE' unless seen.add?(entry[:id])

      normalize_extension(entry, row) if paginated
      items << entry
      rows << row
    end
    [items, rows]
  end

  # A paginated alias can be a description. Only use a technical number that
  # round-trips through the configured adapter. Never infer a tenant from a row.
  def normalize_extension(entry, row)
    return if entry[:name].match?(/\A[0-9]{3,4}\z/)

    number = @mapping.extension_number(row['name'])
    return unless number

    row['alias_name'] = entry[:name] if row['alias_name'].nil?
    entry[:name] = number
  end

  def extract(data, key)
    raise Pabx::Error, 'INVALID_RESPONSE' unless data.is_a?(Hash)
    raise Pabx::Error, 'INVALID_RESPONSE' if (key == 'queues' || data.key?('status')) && [true, 1, '1', 'ok', 'success'].exclude?(data['status'])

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
    raise Pabx::Error, 'INVALID_RESPONSE' unless id.match?(/\A[1-9][0-9]{0,14}\z/) && valid_name?(name)

    { id: id, name: resource == 'numbers' ? masked_number(name) : name.strip }
  end

  def valid_name?(name)
    name.is_a?(String) && name.strip.length.between?(1, 120) && !name.match?(/[[:cntrl:]]/)
  end

  def masked_number(value)
    digits = value.gsub(/[^0-9]/, '')
    raise Pabx::Error, 'INVALID_RESPONSE' unless digits.length.between?(5, 20)

    "•••• #{digits.last(4)}"
  end
end
