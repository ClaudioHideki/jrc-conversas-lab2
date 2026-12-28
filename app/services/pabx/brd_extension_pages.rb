# frozen_string_literal: true

# The provider paginates independently of Control Desk. Only request page numbers
# on the configured path, within the caller's verified session.
class Pabx::BrdExtensionPages
  SUCCESS = [true, 1, '1', 'ok', 'success'].freeze
  FIELDS = %w[id accountcode name alias alias_name ddd tronco identify gravacao sigame bloqfixo bloqcel bloqinterno bloqintl updated_at].freeze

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

  def envelope(data)
    invalid! unless data.is_a?(Hash)
    @verify.call(data) if data.key?('accountcode')
    reject_errors!(data)
    page = data['ramais']
    status = data['status']
    if page.is_a?(Hash) && status.is_a?(Hash)
      # Per-extension state is not a global success flag.
      reject_errors!(status)
    else
      verify_status!(data)
    end
    page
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
    invalid! unless [last, size, total].all?(Integer) && size.positive? && total >= 0
    invalid! unless last == [1, (total + size - 1) / size].max
    [last, size, total]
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

  def project(row)
    invalid! unless row.is_a?(Hash)
    fields = row.slice(*FIELDS)
    # The catalog checks the type and scope of accountcode before using each row.
    invalid! if fields.except('accountcode').values.any? { |value| value.is_a?(Hash) || value.is_a?(Array) }
    fields
  end
end
