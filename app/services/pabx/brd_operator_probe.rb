# frozen_string_literal: true

# A054 is indexed by customer, while A056/A057 address one DID within that list.
# Keep the full values only in memory, never in a public result or a receipt.
class Pabx::BrdOperatorProbe
  NUMBER = /\A\+?\d{5,20}\z/
  DIDS = %w[A055 A056 A057].freeze
  CONTEXTS = %w[A048 A049 A050 A051].freeze

  attr_reader :created_id

  def initialize(client, mapping, command)
    @client = client
    @mapping = mapping
    @operation = command.operation.id
    @values = command.values
    @did = DIDS.include?(@operation)
    @key = @did ? 'alias' : 'context'
    @id = @values['id']
  end

  def before
    rows = directory
    @previous = rows.index_by { |row| row['id'] }
    target = @previous[@id]
    invalid! if @id && !target
    invalid! if @values[@key] && rows.any? { |row| row[@key] == @values[@key] && row['id'] != @id }

    { snapshot: JrcContactCenter::ConfigurationRevision.content_token([@mapping.accountcode, target]) }
  end

  def after(reply)
    rows = directory
    target = rows.find { |row| row['id'] == @id }
    return deletion_state(rows) if @operation == 'A057'
    return creation_state(reply, rows) unless @id

    target && target == expected ? 'confirmed' : 'uncertain'
  end

  # Internal result adapter for BrdQuery, which validates page order and totals.
  def call(data)
    Pabx::BrdProjection.new(@mapping).call(data)
    rows = data.is_a?(Hash) ? directory_rows(data) : data
    invalid! unless rows.is_a?(Array)

    { rows: rows.map { |row| normalize(row) } }
  end

  private

  def directory_rows(data)
    # Without numeric page metadata a partial directory cannot prove absence.
    if data.key?('meta')
      meta = data['meta']
      invalid! unless meta.is_a?(Hash) && meta.key?('current_page')
    elsif data.keys.intersect?(%w[total per_page links next_page_url next])
      invalid! unless data.key?('current_page')
    end
    data['data']
  end

  def directory
    input = @did ? { 'id' => @mapping.accountcode.to_s } : {}
    operation = Pabx::BrdOperations.new(@did ? 'A054' : 'A047')
    request = Pabx::BrdTransport.new(operation, input)
    rows = Pabx::BrdQuery.new(@client, @mapping, request, result: self).call.fetch(:rows)
    invalid! unless rows.pluck('id').uniq.length == rows.length && rows.pluck(@key).uniq.length == rows.length

    rows
  end

  def normalize(row)
    invalid! unless row.is_a?(Hash) && row['id'].to_s.match?(/\A[1-9]\d{0,14}\z/)
    result = row.slice(*(@did ? %w[alias obs] : %w[name context status]))
    invalid! unless @did ? valid_number?(result) : valid_context?(result)

    result.merge('id' => row['id'].to_s)
  end

  def valid_number?(row)
    row['alias'].is_a?(String) && row['alias'].match?(NUMBER) && (row['obs'].nil? || row['obs'].is_a?(String))
  end

  def valid_context?(row)
    row['context'].is_a?(String) && row['context'].present? && row['name'].is_a?(String) && %w[active inactive].include?(row['status'])
  end

  def expected
    changes = @values.except('accountcode', 'id')
    changes['status'] = 'active' if @operation == 'A050'
    changes['status'] = 'inactive' if @operation == 'A051'
    @previous.fetch(@id).merge(changes)
  end

  def deletion_state(rows)
    return 'uncertain' unless (@previous.keys - rows.pluck('id')) == [@id]
    return 'uncertain' if rows.any? { |row| row['alias'] == @previous.fetch(@id)['alias'] }

    'confirmed'
  end

  def creation_state(reply, rows)
    data = reply.is_a?(Hash) && (reply['data'] || reply)
    return 'accepted' unless data.is_a?(Hash) && data['id'].present?

    id = data['id'].to_s
    target = rows.find { |row| row['id'] == id }
    return 'uncertain' unless new_match?(target, id)

    @created_id = id
    'confirmed'
  end

  def new_match?(target, id)
    target && !@previous.key?(id) && @values.except('accountcode').all? { |key, val| target[key] == val }
  end

  def invalid!
    raise Pabx::Error, 'INVALID_RESPONSE'
  end
end
