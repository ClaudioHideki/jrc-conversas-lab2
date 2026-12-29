require 'ssrf_filter'

# SsrfFilter pins a public DNS result, verifies TLS and refuses redirects.
# No response body, URL, credential or provider exception is logged.
class Pabx::Client
  MAX_JSON_BYTES = 2.megabytes
  MAX_RECORDING_BYTES = 20.megabytes

  def initialize(integration)
    @integration = integration
    @settings = Pabx::Settings.new(integration)
    @settings.validate!
    raise Pabx::Error, 'CONFIGURATION_MISSING' unless @settings.configured?
  end

  def inspect
    '#<Pabx::Client [FILTERED]>'
  end

  def request(method, path, payload = nil, recording: false)
    2.times do |attempt|
      bearer = token
      raise Pabx::Error, 'TENANT_MISMATCH' if @verified_session && bearer != @verified_session

      response = exchange(method, path, payload, token: bearer, recording: recording)
      if response[:status] == 401
        expire_session!
        next if attempt.zero?
      end
      validate_status!(response[:status])
      return response if recording

      return parse_json(response[:body])
    end
  end

  # The dashboard proves the tenant of one bearer only. An automatic
  # reauthentication midway through an inventory read invalidates that proof.
  def with_verified_session
    previous = @verified_session
    original = @verified_session = token
    result = yield
    raise Pabx::Error, 'TENANT_MISMATCH' unless original == @token

    result
  ensure
    @verified_session = previous
  end

  # The same authenticated session must span the tenant check, write and readback.
  def with_publication_session
    @publication_session = token
    @write_used = false
    with_verified_session { yield }
  ensure
    @publication_session = nil
  end

  def deliver(command)
    authorize_delivery!
    raise Pabx::Error, 'INVALID_REQUEST' unless command.is_a?(Pabx::BrdCommand)

    @write_used = true
    response = exchange(command.verb, command.path, command, token: @publication_session)
    validate_status!(response.fetch(:status))
    return {} unless response[:content_type] == 'application/json' && response[:body].present?

    result = parse_json(response[:body])
    raise Pabx::Error, 'INVALID_RESPONSE' unless result.is_a?(Hash)

    result
  end

  def login_with_code!(code)
    raise Pabx::Error, 'FORBIDDEN' if operator_session? || @verified_session || @token
    raise Pabx::Error, 'INVALID_REQUEST' unless code.is_a?(String) && code.match?(/\A\d{6}\z/)

    fields = { email: @integration.pabx_username, password: @integration.pabx_password, two_factor_code: code }
    response = exchange(:post, '/api/v1/auth/login', fields)
    validate_status!(response[:status])
    accept_login_code(response)
  end

  def remember_verified_login!
    raise Pabx::Error, 'FORBIDDEN' unless @second_factor && @verified_session && @verified_session == @token

    Rails.cache.write(cache_key, ActiveRecord::Encryption.encryptor.encrypt(@token), expires_in: 5.minutes)
  end

  def perform_operation(command)
    authorize_operation!(command)
    reply = exchange(command.verb, command.path, command, token: @token, recording: command.media?)
    validate_status!(reply.fetch(:status))
    Rails.cache.delete(cache_key) if command.operation.id == 'C012'
    operation_result(command, reply)
  end

  private

  def expire_session!
    Rails.cache.delete(cache_key)
    raise Pabx::Error, 'INVALID_CREDENTIALS' if @publication_session || @second_factor

    @token = nil
  end

  def accept_login_code(response)
    result = Pabx::Contract.at(parse_json(response[:body]), @settings.value('token_path', 'token'))
    raise Pabx::Error, 'INVALID_TOKEN_RESPONSE' unless result.is_a?(String) && result.match?(/\A[!-~]{1,8192}\z/)

    @token = result
    @second_factor = true
  end

  def authorize_delivery!
    raise Pabx::Error, 'FORBIDDEN' unless @publication_session && @publication_session == @token && !@write_used
  end

  def authorize_operation!(command)
    raise Pabx::Error, 'INVALID_REQUEST' unless command.is_a?(Pabx::BrdTransport)
    raise Pabx::Error, 'FORBIDDEN' unless @verified_session && @token == @verified_session
    raise Pabx::Error, 'FORBIDDEN' unless command.operation.operator? == operator_session?
    return unless command.operation.writing?

    authorize_delivery!
    @write_used = true
  end

  def operation_result(command, reply)
    return reply if command.media?
    if %w[C066 C104 C109 C113 C123].include?(command.operation.id) && %w[text/csv application/csv].include?(reply[:content_type])
      return reply.fetch(:body)
    end
    return {} if reply[:status] == 204

    parse_json(reply.fetch(:body))
  end

  def operator_session?
    false
  end

  def token
    @token ||= Rails.cache.fetch(cache_key, expires_in: 5.minutes) do
      response = exchange(:post, '/api/v1/auth/login', { email: @integration.pabx_username, password: @integration.pabx_password })
      validate_status!(response[:status])
      result = Pabx::Contract.at(parse_json(response[:body]), @settings.value('token_path', 'token'))
      raise Pabx::Error, 'INVALID_TOKEN_RESPONSE' unless result.is_a?(String) && /\A[!-~]{1,8192}\z/.match?(result)

      ActiveRecord::Encryption.encryptor.encrypt(result)
    end.then { |encrypted| ActiveRecord::Encryption.encryptor.decrypt(encrypted) }
  end

  def cache_key
    "pabx/token/#{@integration.account_id}/#{@integration.id}/#{@settings.fingerprint}"
  end

  def command_payload?(payload)
    payload.is_a?(Pabx::BrdCommand) || payload.is_a?(Pabx::BrdTransport)
  end

  def exchange(method, path, payload, token: nil, recording: false)
    url = @settings.data.fetch('base_url').delete_suffix('/') + path
    raise Pabx::Error, 'INVALID_ENDPOINT' unless path.start_with?('/api/v1/') && !path.include?('..')

    headers = { 'Content-Type' => 'application/json', 'Accept' => recording ? 'audio/*,application/octet-stream' : 'application/json' }
    headers['Authorization'] = "Bearer #{token}" if token
    result = nil
    command = command_payload?(payload)
    body = command ? payload.encode(headers) : payload&.to_json
    options = { open_timeout: 3, read_timeout: @settings.value('timeout_seconds', 15), verify_mode: OpenSSL::SSL::VERIFY_PEER }
    options[:max_retries] = 0 if command
    SsrfFilter.public_send(method, url, headers: headers, body: body, max_redirects: 0, http_options: options) do |response|
      result = read_response(response, recording)
    end
    result
  rescue Timeout::Error
    raise Pabx::Error, 'TIMEOUT', cause: nil
  rescue SsrfFilter::Error, Resolv::ResolvError
    raise Pabx::Error, 'UNSAFE_ORIGIN', cause: nil
  rescue SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError
    raise Pabx::Error, 'UNAVAILABLE', cause: nil
  end

  def read_response(response, recording)
    body = +''.b
    response.read_body do |chunk|
      body << chunk
      raise Pabx::Error, 'RESPONSE_TOO_LARGE' if body.bytesize > (recording ? MAX_RECORDING_BYTES : MAX_JSON_BYTES)
    end
    { status: response.code.to_i, body: body, content_type: response['Content-Type'].to_s.split(';').first }
  end

  def validate_status!(status)
    return if (200..299).cover?(status)

    raise Pabx::Error, { 401 => 'INVALID_CREDENTIALS', 403 => 'FORBIDDEN', 404 => 'NOT_FOUND',
                         410 => 'EXPIRED', 422 => 'INVALID_REQUEST', 429 => 'RATE_LIMITED' }.fetch(status, 'PROVIDER_ERROR')
  end

  def parse_json(body)
    value = JSON.parse(body)
    raise Pabx::Error, 'INVALID_RESPONSE' unless value.is_a?(Hash) || value.is_a?(Array)

    value
  rescue JSON::ParserError, TypeError
    raise Pabx::Error, 'INVALID_RESPONSE', cause: nil
  end
end
