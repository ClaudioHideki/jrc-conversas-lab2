# frozen_string_literal: true

require 'ssrf_filter'

class JrcBemtevi::Client
  class Error < StandardError
    attr_accessor :source
  end

  CUSTOMER_ENDPOINTS = %i[emails phones subscriptions voip supports logins].freeze
  BILLING_FILTERS = { bills: 1, paid_bills: 0 }.freeze
  PATHS = {
    customers: '/cliente', emails: '/cliente/email', phones: '/cliente/celular',
    addresses: '/cliente/endereco', subscriptions: '/cliente/planos', plans: '/planos', bills: '/cobrancas',
    paid_bills: '/cobrancas', voip: '/cliente/voip', supports: '/suportes',
    logins: '/planos/login', radius_groups: '/radiosGrupo'
  }.freeze
  MAX_RESPONSE_BYTES = 64.megabytes
  NO_RECORDS_MESSAGE = /\A(?:nenhum (?:registro|dado|resultado) encontrado|nao (?:ha|existem) registros)[.!]?\z/
  NO_CUSTOMER_DETAILS = {
    customers: /clientes?/,
    emails: /e-?mails?/,
    phones: /celular(?:es)?|telefones?/,
    addresses: /endere[cç]os?/,
    subscriptions: /planos?/,
    plans: /planos?/,
    voip: /contas? voip|voip/,
    supports: /suportes?/,
    logins: /logins?/,
    radius_groups: /grupos?/,
    bills: /cobran[cç]as?/,
    paid_bills: /cobran[cç]as?/
  }.freeze

  def self.valid_url?(value)
    uri = URI.parse(value.to_s)
    uri.is_a?(URI::HTTPS) && uri.host.present? && uri.userinfo.nil? && uri.query.nil? && uri.fragment.nil? &&
      uri.path.match?(%r{\A(?:/[a-zA-Z0-9_-]+)*/?\z})
  rescue URI::InvalidURIError
    false
  end

  def initialize(integration)
    @base_url = integration.base_url
    @token = integration.token
    raise Error, 'invalid_configuration' unless self.class.valid_url?(@base_url) && /\A[!-~]{1,256}\z/.match?(@token.to_s)
  end

  def inspect
    '#<JrcBemtevi::Client [FILTERED]>'
  end

  def fetch(endpoint, customer_code: nil, radius_agent_code: nil, username: nil)
    query, payload = request_filters(endpoint, customer_code, radius_agent_code, username)
    path = PATHS.fetch(endpoint)
    path += "?#{URI.encode_www_form(query)}" if query.present?

    response = nil
    SsrfFilter.get(@base_url + path, headers: { 'token' => @token, 'Accept' => 'application/json', 'Content-Type' => 'application/json' },
                   sensitive_headers: ['token'], body: payload.to_json, max_redirects: 0,
                   http_options: { open_timeout: 5, read_timeout: 60, write_timeout: 5, max_retries: 0,
                                   verify_mode: OpenSSL::SSL::VERIFY_PEER }) do |result|
      response = read_response(result)
    end
    parse_records(response, endpoint)
  rescue Error => e
    e.source = self.class.error_source(endpoint)
    raise
  rescue JSON::ParserError, EncodingError
    raise endpoint_error('invalid_response', endpoint), cause: nil
  rescue SsrfFilter::Error, Resolv::ResolvError
    raise endpoint_error('invalid_origin', endpoint), cause: nil
  rescue Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError
    raise endpoint_error('unavailable', endpoint), cause: nil
  end

  def self.error_source(endpoint)
    return "/cobrancas?abertas=#{BILLING_FILTERS.fetch(endpoint)}" if BILLING_FILTERS.key?(endpoint)

    PATHS[endpoint]
  end

  private

  def endpoint_error(message, endpoint)
    Error.new(message).tap { |error| error.source = self.class.error_source(endpoint) }
  end

  def request_filters(endpoint, customer_code, radius_agent_code, username)
    return billing_filters(endpoint, customer_code) if BILLING_FILTERS.key?(endpoint)
    if endpoint == :radius_groups
      raise Error, 'invalid_configuration' if radius_agent_code.blank? || username.blank?

      return [{ codagenteexterno: radius_agent_code, username: username }, {}]
    end
    return [{}, {}] unless CUSTOMER_ENDPOINTS.include?(endpoint)
    raise Error, 'invalid_response' if customer_code.blank?

    filter = { codcliente: customer_code }
    body = endpoint == :supports ? { codcliente: Integer(customer_code.to_s, 10, exception: false) || customer_code } : {}
    [filter, body]
  end

  def billing_filters(endpoint, customer_code)
    status = { abertas: BILLING_FILTERS.fetch(endpoint) }
    return [{}, status] if endpoint == :bills && customer_code.nil?

    code = Integer(customer_code.to_s, 10, exception: false)
    raise Error, 'invalid_response' unless code&.positive?

    filter = { codcliente: code }.merge(status)
    [filter, filter]
  end

  def read_response(response)
    raise Error, 'invalid_token' if %w[401 403].include?(response.code)
    raise Error, 'rate_limited' if response.code == '429'
    raise Error, 'invalid_origin' if response.is_a?(Net::HTTPRedirection)
    raise Error, 'unavailable' unless response.code == '200'

    body = +''.b
    response.read_body do |chunk|
      body << chunk
      raise Error, 'response_too_large' if body.bytesize > MAX_RESPONSE_BYTES
    end
    JSON.parse(body, decimal_class: BigDecimal)
  end

  def parse_records(response, endpoint)
    return validate_records(response) if response.is_a?(Array)
    return [] if no_records_response?(response, endpoint)

    raise Error, 'invalid_response' unless response.is_a?(Hash) && response.key?('data')
    raise Error, 'invalid_response' if response['error'].present? || response['success'] == false || response['status'] == false

    rows = response['data']
    rows = [rows] if rows.is_a?(Hash) && rows.present?
    rows = validate_records(rows)
    paging = response['pagination'].is_a?(Hash) ? response['pagination'] : response
    total = Integer(paging['total'].to_s, exception: false)
    if paging['next'].present? || paging['next_page'].present? || paging['has_more'] == true || (total && total > rows.size)
      raise Error, 'incomplete_response'
    end

    rows
  end

  def no_records_response?(response, endpoint)
    return false unless response.is_a?(Hash) && response.keys == ['msg'] && response['msg'].is_a?(String)

    message = I18n.transliterate(response['msg']).squish.downcase
    return true if NO_RECORDS_MESSAGE.match?(message)

    subject = NO_CUSTOMER_DETAILS[endpoint]
    return false unless subject

    /\Anenhum(?:a)? #{subject} encontrad[oa]s?[.!]?\z/.match?(message) ||
      /\Anenhum cliente encontrado,? (?:ou|nem) #{subject} encontrad[oa]s?[.!]?\z/.match?(message)
  end

  def validate_records(rows)
    raise Error, 'invalid_response' unless rows.is_a?(Array) && rows.all?(Hash)

    rows
  end
end
