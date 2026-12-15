# frozen_string_literal: true

require 'ssrf_filter'

class JrcBemtevi::Client
  class Error < StandardError; end

  CUSTOMER_ENDPOINTS = %i[emails phones subscriptions].freeze
  PATHS = {
    customers: '/cliente', emails: '/cliente/email', phones: '/cliente/celular',
    addresses: '/cliente/endereco', subscriptions: '/cliente/planos', plans: '/planos', bills: '/cobrancas'
  }.freeze
  MAX_RESPONSE_BYTES = 64.megabytes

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

  def fetch(endpoint, customer_code: nil)
    path = PATHS.fetch(endpoint)
    payload = endpoint == :bills ? { abertas: 1 } : {}
    if CUSTOMER_ENDPOINTS.include?(endpoint)
      raise Error, 'invalid_response' if customer_code.blank?

      path += "?#{URI.encode_www_form(codcliente: customer_code)}"
    end

    response = nil
    SsrfFilter.get(@base_url + path, headers: { 'token' => @token, 'Accept' => 'application/json', 'Content-Type' => 'application/json' },
                   sensitive_headers: ['token'], body: payload.to_json, max_redirects: 0,
                   http_options: { open_timeout: 5, read_timeout: 60, write_timeout: 5, max_retries: 0,
                                   verify_mode: OpenSSL::SSL::VERIFY_PEER }) do |result|
      response = read_response(result)
    end
    parse_records(response)
  rescue JSON::ParserError, EncodingError
    raise Error, 'invalid_response', cause: nil
  rescue SsrfFilter::Error, Resolv::ResolvError
    raise Error, 'invalid_origin', cause: nil
  rescue Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError
    raise Error, 'unavailable', cause: nil
  end

  private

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

  def parse_records(response)
    return validate_records(response) if response.is_a?(Array)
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

  def validate_records(rows)
    raise Error, 'invalid_response' unless rows.is_a?(Array) && rows.all?(Hash)

    rows
  end
end
