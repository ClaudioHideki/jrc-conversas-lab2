# frozen_string_literal: true

# Separate service principal, pinned to one origin and provider user.
# Never fall back to the tenant's token or cache an operator bearer.
class Pabx::BrdOperatorClient < Pabx::Client
  def self.configured?(integration)
    url = ENV.fetch('JRC_BRD_OPERATOR_URL', nil)
    url.present? && url.start_with?('https://') && url == integration.pabx_settings['base_url'] &&
      ENV.fetch('JRC_BRD_OPERATOR_ID', nil).to_s.match?(/\A[1-9]\d{0,14}\z/) && ENV.fetch('JRC_BRD_OPERATOR_EMAIL', nil).present? &&
      ENV.fetch('JRC_BRD_OPERATOR_EMAIL', nil) != integration.pabx_username && ENV.fetch('JRC_BRD_OPERATOR_PASSWORD', nil).present?
  end

  def initialize(integration, code: nil)
    super(integration)
    raise Pabx::Error, 'FORBIDDEN' unless self.class.configured?(integration)
    raise Pabx::Error, 'INVALID_REQUEST' unless code.nil? || (code.is_a?(String) && code.match?(/\A\d{6}\z/))

    @code = code
  end

  def request(*)
    raise Pabx::Error, 'FORBIDDEN'
  end

  def deliver(*)
    raise Pabx::Error, 'FORBIDDEN'
  end

  private

  def operator_session?
    true
  end

  def token
    return @token if @token

    email = ENV.fetch('JRC_BRD_OPERATOR_EMAIL')
    fields = { email: email, password: ENV.fetch('JRC_BRD_OPERATOR_PASSWORD'), two_factor_code: @code }.compact
    reply = exchange(:post, '/api/v1/auth/login', fields)
    validate_status!(reply[:status])
    data = parse_json(reply[:body])
    verify_identity!(data, email)
    raise Pabx::Error, 'INVALID_TOKEN_RESPONSE' unless data['token'].is_a?(String) && data['token'].match?(/\A[!-~]{1,8192}\z/)

    @token = data['token']
  end

  def verify_identity!(data, email)
    user = data['user'] if data.is_a?(Hash)
    valid = user.is_a?(Hash) && user['id'].to_s == ENV.fetch('JRC_BRD_OPERATOR_ID') && user['email'] == email
    raise Pabx::Error, 'TENANT_MISMATCH' unless valid
  end
end
