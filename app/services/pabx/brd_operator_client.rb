# frozen_string_literal: true

# An operator can never fall back to the tenant's token or login cache.
class Pabx::BrdOperatorClient < Pabx::Client
  def self.configured?(integration)
    url = ENV.fetch('JRC_BRD_OPERATOR_URL', nil)
    url.present? && url.start_with?('https://') && url == integration.pabx_settings['base_url'] &&
      ENV.fetch('JRC_BRD_OPERATOR_ID', nil).to_s.match?(/\A[1-9]\d{0,14}\z/) && ENV.fetch('JRC_BRD_OPERATOR_EMAIL', nil).present? &&
      ENV.fetch('JRC_BRD_OPERATOR_EMAIL', nil) != integration.pabx_username && ENV.fetch('JRC_BRD_OPERATOR_PASSWORD', nil).present?
  end

  def initialize(integration, code: nil, identity: nil)
    super(integration)
    @identity = identity
    return if @identity

    raise Pabx::Error, 'FORBIDDEN' unless self.class.configured?(integration)
    raise Pabx::Error, 'INVALID_REQUEST' unless code.nil? || (code.is_a?(String) && code.match?(/\A\d{6}\z/))

    @code = code
  end

  def authenticate!(password, code)
    raise Pabx::Error, 'FORBIDDEN' unless @identity
    raise Pabx::Error, 'INVALID_REQUEST' unless password.is_a?(String) && password.present? && password.bytesize <= 1024
    raise Pabx::Error, 'INVALID_REQUEST' unless code.is_a?(String) && code.match?(/\A\d{6}\z/)

    bearer = login({ email: @identity.fetch(:email), password: password, two_factor_code: code }, @identity.fetch(:id))
    verify_factor!(bearer)
    bearer
  end

  def resume!(bearer, &invalidate)
    raise Pabx::Error, 'FORBIDDEN' unless @identity && bearer.present?

    @token = bearer
    @invalidate = invalidate
    self
  end

  def request(*)
    raise Pabx::Error, 'FORBIDDEN'
  end

  def deliver(*)
    raise Pabx::Error, 'FORBIDDEN'
  end

  private

  # The provider accepts logins without TOTP on accounts without enrollment.
  # Require the affirmative self-status from the same authenticated principal.
  def verify_factor!(bearer)
    reply = exchange(:get, '/api/v1/auth/2fa/status', nil, token: bearer)
    validate_status!(reply.fetch(:status))
    data = parse_json(reply[:body])
    raise Pabx::Error, 'OPERATOR_MFA_UNVERIFIED' unless data.is_a?(Hash) && data['enabled'] == true

    validate_individual_reply!(data)
  end

  def validate_individual_reply!(data)
    Pabx::ScopeMapping.validate_status!(data)
    raise Pabx::Error, 'INVALID_RESPONSE' if data['error'].present? || data['errors'].present? || data['two_factor_required'].present?
  end

  def operator_session?
    true
  end

  def token
    return @token if @token

    raise Pabx::Error, 'OPERATOR_SESSION_EXPIRED' if @identity

    email = ENV.fetch('JRC_BRD_OPERATOR_EMAIL')
    fields = { email: email, password: ENV.fetch('JRC_BRD_OPERATOR_PASSWORD'), two_factor_code: @code }.compact
    @token = login(fields, ENV.fetch('JRC_BRD_OPERATOR_ID'))
  end

  def validate_status!(status)
    if @invalidate && [401, 403, 410].include?(status)
      @invalidate.call
      raise Pabx::Error, 'OPERATOR_SESSION_EXPIRED'
    end

    super
  end

  def login(fields, expected_id)
    reply = exchange(:post, '/api/v1/auth/login', fields)
    validate_status!(reply[:status])
    data = parse_json(reply[:body])
    verify_identity!(data, fields.fetch(:email), expected_id)
    validate_individual_reply!(data) if @identity
    raise Pabx::Error, 'INVALID_TOKEN_RESPONSE' unless data['token'].is_a?(String) && data['token'].match?(/\A[!-~]{1,8192}\z/)

    data['token']
  end

  def verify_identity!(data, email, expected_id)
    user = data['user'] if data.is_a?(Hash)
    valid = user.is_a?(Hash) && user['id'].to_s == expected_id.to_s && user['email'] == email
    raise Pabx::Error, 'TENANT_MISMATCH' unless valid
  end
end
