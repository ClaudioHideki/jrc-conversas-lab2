require 'net/http'
require 'openssl'
require 'uri'

class JrcMeet::Client
  PATH = '/api/integrations/jrconversa/meetings'.freeze
  TRANSPORT_ERRORS = [Timeout::Error, IOError, SocketError, SystemCallError, OpenSSL::SSL::SSLError, Net::ProtocolError].freeze

  class Error < StandardError
    attr_reader :status

    def initialize(code, status)
      super(code)
      @status = status
    end
  end

  def self.enabled_for?(account_id)
    ENV['JRC_MEET_ACCOUNT_ID'].present? && ENV['JRC_MEET_ACCOUNT_ID'] == account_id.to_s &&
      ENV['JRC_MEET_ORIGIN'].present? && ENV['JRC_MEET_SERVICE_SECRET'].present?
  end

  def initialize(account:, user:)
    @origin = URI.parse(ENV.fetch('JRC_MEET_ORIGIN'))
    unless @origin.is_a?(URI::HTTPS) && @origin.host.present? && !@origin.userinfo &&
           !@origin.query && !@origin.fragment && ['', '/'].include?(@origin.path)
      raise Error.new('MEET_UNAVAILABLE', 503)
    end

    @secret = ENV.fetch('JRC_MEET_SERVICE_SECRET')
    @context = { account_id: account.id.to_s, source_type: 'agent_dashboard', source_id: user.id.to_s }
    @actor = { id: user.id.to_s, name: user.name }
  rescue URI::InvalidURIError
    raise Error.new('MEET_UNAVAILABLE', 503)
  end

  def list
    exchange(Net::HTTP::Get, "#{PATH}?#{URI.encode_www_form(@context)}")
  end

  def create(attributes)
    exchange(Net::HTTP::Post, PATH, @context.merge(actor: @actor, **attributes))
  end

  def update(id, attributes)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/update", @context.merge(actor: @actor, **attributes))
  end

  def archive(id)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/archive", @context.merge(actor: @actor))
  end

  def moderator_invite(id, action, attributes)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/#{action}", @context.merge(actor: @actor, **attributes))
  end

  def start(id)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/start", @context.merge(actor: @actor))
  end

  def minutes_recordings(id)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/minutes-list", @context.merge(actor: @actor))
  end

  def minutes(id, record_id)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/minutes-status", @context.merge(actor: @actor, record_id: record_id))
  end

  def generate_minutes(id, record_id)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/minutes-generate", @context.merge(actor: @actor, record_id: record_id, confirmed: true))
  end

  def minutes_pdf(id, record_id)
    exchange(Net::HTTP::Post, "#{PATH}/#{id}/minutes-pdf", @context.merge(actor: @actor, record_id: record_id))
  end

  private

  def exchange(request_class, target, attributes = nil)
    body = attributes ? attributes.to_json : ''
    timestamp = Time.now.to_i.to_s
    message = "#{timestamp}:#{request_class::METHOD}:#{target}:#{body}"
    request = request_class.new(target, {
                                  'Accept' => 'application/json',
                                  'Content-Type' => 'application/json',
                                  'X-JRC-Timestamp' => timestamp,
                                  'X-JRC-Signature' => OpenSSL::HMAC.hexdigest('SHA256', @secret, message)
                                })
    request.body = body if attributes

    http = Net::HTTP.new(@origin.host, @origin.port, nil)
    http.use_ssl = true
    http.open_timeout = 3
    http.read_timeout = 20
    http.write_timeout = 5
    http.max_retries = 0
    response = http.start { |connection| connection.request(request) }
    decode(response, target)
  rescue *TRANSPORT_ERRORS
    raise Error.new('MEET_UNAVAILABLE', 503)
  end

  def decode(response, target)
    raise Error.new('MEET_UNAVAILABLE', 503) if response.code.to_i >= 500 || response.is_a?(Net::HTTPRedirection)

    payload = JSON.parse(response.body.to_s)
    raise Error.new('MEET_UNAVAILABLE', 503) unless payload.is_a?(Hash)
    if response.is_a?(Net::HTTPSuccess)
      { 'guest_url' => '/join/', 'moderator_url' => '/engine/', 'moderator_invite_url' => '/join/moderador' }.each do |field, prefix|
        next unless payload.key?(field)

        validate_link(payload[field], prefix)
      end
      payload.fetch('items', []).each { |room| validate_link(room.fetch('guest_url'), '/join/') } if target.start_with?("#{PATH}?")
      return payload
    end

    status = response.code.to_i
    code = payload['error']
    raise Error.new('MEET_UNAVAILABLE', 503) unless [400, 403, 404, 409, 429].include?(status) && code.to_s.match?(/\A[A-Z_]+\z/)

    raise Error.new(code, status)
  rescue JSON::ParserError, KeyError, TypeError, URI::InvalidURIError
    raise Error.new('MEET_UNAVAILABLE', 503)
  end

  def validate_link(value, path_prefix)
    uri = URI.parse(value)
    return if uri.is_a?(URI::HTTPS) && uri.host == @origin.host && uri.port == @origin.port &&
              !uri.userinfo && uri.path.start_with?(path_prefix)

    raise Error.new('MEET_UNAVAILABLE', 503)
  end
end
