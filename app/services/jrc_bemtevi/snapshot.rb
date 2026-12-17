# frozen_string_literal: true

class JrcBemtevi::Snapshot
  CLIENT_CODE = %w[cod_cliente codcliente cli_clientes_codcliente].freeze
  PLAN_CODE = %w[cod_plano codplano].freeze
  VOIP_ACCOUNT_CODE = /\A[^\p{C}\p{Zl}\p{Zp}]+\z/
  ADDRESS_FIELDS = {
    street: %w[rua logradouro], number: %w[numero], complement: %w[complemento], district: %w[bairro],
    post_code: %w[cep], city: %w[cidade municipio], city_code: %w[cod_cidade codcidade],
    state: %w[uf estado], state_code: %w[cod_estado codestado]
  }.freeze

  def initialize(client, radius_agent_code: nil)
    @client = client
    @radius_agent_code = radius_agent_code
  end

  def call
    customers = index_by_code(:customers, CLIENT_CODE) do |row|
      cnpj = JrcCustomers::TaxIdentifier.normalize(row['cpfcnpj'])
      { cnpj: cnpj && JrcCustomers::TaxIdentifier.cnpj_valid?(cnpj) ? cnpj : nil,
        name: field(row, %w[razaosocial nome nomefantasia]) }
    end
    names = index_by_code(:plans, PLAN_CODE) { |row| field(row, %w[nome descricao]) }
    addresses = group_by_customer(:addresses)
    open_bills = bulk_open_bills
    customers.map do |code, identity|
      bills = open_bills ? open_bills.fetch(code, []) : customer_bills(:bills, code)
      paid = customer_bills(:paid_bills, code)
      { customer_code: code, cnpj: identity[:cnpj],
        details: details(code, identity, names, addresses.fetch(code, []), bills, paid) }
    end
  end

  private

  def bulk_open_bills
    group_by_customer(:bills)
  rescue JrcBemtevi::Client::Error => e
    raise unless %w[response_too_large incomplete_response].include?(e.message)

    nil
  end

  def customer_bills(endpoint, code)
    with_source(endpoint) do
      @client.fetch(endpoint, customer_code: code).each do |row|
        raise JrcBemtevi::Client::Error, 'invalid_response' unless optional_code(row, CLIENT_CODE) == code
      end
    end
  end

  def details(code, identity, names, addresses, bills, paid)
    { name: identity[:name],
      emails: customer_fields(:emails, code, %w[email]),
      phones: customer_fields(:phones, code, %w[numero celular telefone]),
      addresses: addresses.map { |row| ADDRESS_FIELDS.transform_values { |keys| field(row, keys) }.compact }.reject(&:empty?).uniq,
      plans: for_customer(:subscriptions, code) { |rows| rows.map { |row| subscription(row, names) }.uniq },
      bills: billing_documents(bills, paid, names), paid_bills_synced: true,
      voip_accounts: voip_accounts(code), support_records: support_records(code), radius_groups: radius_groups(code) }
  end

  def for_customer(endpoint, code)
    with_source(endpoint) do
      rows = @client.fetch(endpoint, customer_code: code)
      rows.each do |row|
        returned = optional_code(row, CLIENT_CODE)
        raise JrcBemtevi::Client::Error, 'invalid_response' if returned && returned != code
      end
      yield rows
    end
  end

  def customer_fields(endpoint, code, keys)
    for_customer(endpoint, code) { |rows| rows.filter_map { |row| field(row, keys) }.uniq }
  end

  def subscription(row, names)
    code = required_code(row, PLAN_CODE)
    { code: code, name: names[code] || field(row, %w[nome_plano]),
      reference: optional_code(row, %w[cod_cobranca_cliente_plano codcobrancasclienteplanos]),
      price_cents: money(row, %w[preco_cliente precocliente]),
      activated_on: date(row, %w[data_ativacao dataativacao]),
      deactivated_on: date(row, %w[data_desativacao datadesativacao]) }
  end

  def voip_accounts(code)
    for_customer(:voip, code) do |rows|
      rows.filter_map do |row|
        account_code = optional_code(row, %w[accountcode codconta], pattern: VOIP_ACCOUNT_CODE)
        { code: account_code, domain: field(row, %w[domain dominio]) } if account_code
      end.uniq
    end
  end

  def support_records(code)
    for_customer(:supports, code) do |rows|
      rows.map do |row|
        { code: optional_code(row, %w[codsuporte cod_suporte]), title: field(row, %w[titulo]),
          created_on: date(row, %w[datacadastro data_cadastro]) }.compact
      end.reject(&:empty?).uniq
    end
  end

  def radius_groups(code)
    return unless @radius_agent_code

    logins = customer_fields(:logins, code, %w[login username])
    logins.flat_map do |login|
      @client.fetch(:radius_groups, radius_agent_code: @radius_agent_code, username: login)
             .filter_map { |row| field(row, %w[grupo]) }
    end.uniq.sort
  end

  def billing_documents(open_rows, paid_rows, names)
    documents = {}
    with_source(:bills) { add_bills(documents, open_rows, 'open', names) }
    with_source(:paid_bills) { add_bills(documents, paid_rows, 'paid', names) }
    documents.values.sort_by { |bill| [bill[:due_on], bill[:code]] }
             .map { |bill| bill.merge(plans: bill[:plans].values) }
  end

  def add_bills(documents, rows, status, names)
    rows.each do |row|
      code = required_code(row, %w[codcobranca cod_cobranca])
      due_on = date(row, %w[datavencimento data_vencimento], required: true)
      amount = money(row, %w[valorcobranca valor_cobranca], required: true)
      document = documents[[code, due_on, amount]] ||= { code: code, due_on: due_on, amount_cents: amount, status: status, plans: {} }
      plan = optional_code(row, PLAN_CODE)
      document[:plans][plan] = { code: plan, name: names[plan] } if plan
    end
  end

  def index_by_code(endpoint, keys)
    with_source(endpoint) do
      @client.fetch(endpoint).each_with_object({}) do |row, result|
        key = required_code(row, keys)
        value = yield row
        raise JrcBemtevi::Client::Error, 'invalid_response' if result.key?(key) && result[key] != value

        result[key] = value
      end
    end
  end

  def group_by_customer(endpoint)
    with_source(endpoint) { @client.fetch(endpoint).group_by { |row| required_code(row, CLIENT_CODE) } }
  end

  def with_source(endpoint)
    yield
  rescue JrcBemtevi::Client::Error => e
    e.source ||= JrcBemtevi::Client.error_source(endpoint)
    raise
  end

  def field(row, keys)
    keys.each do |key|
      value = row[key]
      next unless value.is_a?(String) || value.is_a?(Numeric)

      text = value.to_s.strip
      return text.first(255) if text.present?
    end
    nil
  end

  def optional_code(row, keys, pattern: /\A[A-Za-z0-9_.\/-]{1,80}\z/)
    text = field(row, keys)&.sub(/\A(\d+)\.0+\z/, '\1')
    return if text.blank?
    return text if pattern.match?(text)

    raise JrcBemtevi::Client::Error, 'invalid_response'
  end

  def required_code(row, keys)
    optional_code(row, keys) || raise(JrcBemtevi::Client::Error, 'invalid_response')
  end

  def money(row, keys, required: false)
    text = field(row, keys)
    return nil if text.nil? && !required

    text = text.delete('.').tr(',', '.') if text&.match?(/\A-?\d{1,3}(?:\.\d{3})+,\d{1,2}\z/)
    text = text.tr(',', '.') if text&.match?(/\A-?\d+,\d{1,2}\z/)
    number = BigDecimal(text.to_s, exception: false)
    cents = number && (number * 100)
    return cents.to_i if cents&.finite? && cents.frac.zero? && cents.abs < 10**15

    raise JrcBemtevi::Client::Error, 'invalid_response'
  end

  def date(row, keys, required: false)
    text = field(row, keys)
    return nil if !required && (text.nil? || text.casecmp?('none') || text.start_with?('0000-00-00'))

    if text&.match?(/\A\d{4}-\d{2}-\d{2}(?:[T ].*)?\z/)
      return Date.iso8601(text.first(10)).iso8601
    end
    return Date.strptime(text, '%d/%m/%Y').iso8601 if text&.match?(%r{\A\d{2}/\d{2}/\d{4}\z})

    raise JrcBemtevi::Client::Error, 'invalid_response'
  rescue Date::Error
    raise JrcBemtevi::Client::Error, 'invalid_response', cause: nil
  end
end
