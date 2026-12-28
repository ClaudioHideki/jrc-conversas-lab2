# frozen_string_literal: true

# The provider paginates independently of Control Desk. Only request page numbers
# on the configured path, within the caller's verified session.
class Pabx::BrdPages
  SUCCESS = [true, 1, '1', 'ok', 'success'].freeze

  def initialize(client, path, verify)
    @client = client
    @path = path
    @verify = verify
  end

  def each
    first = envelope(@client.request(:get, @path))
    if first.is_a?(Array)
      first.each { |row| yield project(row), false }
      return
    end

    pagination = metadata(first)
    1.upto(pagination.first) do |number|
      page = number == 1 ? first : envelope(@client.request(:get, "#{@path}?page=#{number}"))
      page_rows(page, number, pagination).each do |row|
        fields = project(row)
        raise Pabx::Error, 'TENANT_MISMATCH' unless fields.key?('accountcode')

        yield fields, true
      end
    end
  end

  private

  def invalid!
    raise Pabx::Error, 'INVALID_RESPONSE'
  end

  def verify_status!(object)
    invalid! if object.key?('status') && SUCCESS.exclude?(object['status'])
  end

  def reject_errors!(object)
    invalid! if object.key?('success') && SUCCESS.exclude?(object['success'])
    invalid! if object['error'].present? || object['errors'].present?
  end

  def metadata(page)
    invalid! unless page.is_a?(Hash)
    last, size, total = page.values_at('last_page', 'per_page', 'total')
    invalid! unless valid_sizes?(last, size, total)
    invalid! unless last == [1, (total + size - 1) / size].max
    invalid! if last > 500 || total > 25_000
    [last, size, total]
  end

  def valid_sizes?(last, size, total)
    [last, size, total].all?(Integer) && size.positive? && total >= 0
  end

  def page_rows(page, number, pagination)
    invalid! unless metadata(page) == pagination && page['current_page'].eql?(number)
    reject_errors!(page)
    verify_status!(page)
    @verify.call(page) if page.key?('accountcode')
    _, size, total = pagination
    rows = page['data']
    invalid! unless rows.is_a?(Array) && rows.size == [size, total - ((number - 1) * size)].min
    rows
  end
end
