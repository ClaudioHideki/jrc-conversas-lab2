# frozen_string_literal: true

# Redis contains only ciphertext. The random browser handle cannot authorize a
# request outside this JRC login, operator identity, integration and unit grant.
class JrcContactCenter::BrdOperatorSession
  TTL = 300

  def initialize(binding)
    @scope = Digest::SHA256.hexdigest(binding.to_json)
  end

  def limit_login!(account_id, user_id)
    return if Redis::Alfred.set("brd:operator:login:#{account_id}:#{user_id}", '1', nx: true, ex: 10)

    raise Pabx::Error, 'RATE_LIMITED'
  end

  def issue(bearer)
    handle = SecureRandom.hex(32)
    key = cache_key(handle)
    encrypted = cipher.encrypt_and_sign(bearer, purpose: key, expires_in: TTL)
    raise Pabx::Error, 'UNAVAILABLE' unless Redis::Alfred.setex(key, encrypted, TTL)

    { operator_session: handle, expires_in: TTL }
  end

  def fetch(handle)
    key = cache_key(handle)
    encrypted = Redis::Alfred.get(key)
    value = cipher.decrypt_and_verify(encrypted, purpose: key) if encrypted
    raise Pabx::Error, 'OPERATOR_SESSION_EXPIRED' if value.blank?

    value
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    raise Pabx::Error, 'OPERATOR_SESSION_EXPIRED'
  end

  def disconnect(handle)
    Redis::Alfred.delete(cache_key(handle))
  end

  private

  def cipher
    secret = Rails.application.key_generator.generate_key('jrc/brd/operator-session/v1', 32)
    ActiveSupport::MessageEncryptor.new(secret, cipher: 'aes-256-gcm', serializer: JSON)
  end

  def cache_key(handle)
    raise Pabx::Error, 'OPERATOR_SESSION_EXPIRED' unless handle.is_a?(String) && handle.match?(/\A[a-f0-9]{64}\z/)

    "brd:operator:#{@scope}:#{Digest::SHA256.hexdigest(handle)}"
  end
end
