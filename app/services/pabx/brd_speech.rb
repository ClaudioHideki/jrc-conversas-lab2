# frozen_string_literal: true

# The provider returns a temporary file and an untrusted URL. Only the
# filename in the signed reference can be sent back for registration.
class Pabx::BrdSpeech
  def initialize(origin:, actor:, unit:, scope:)
    @purpose = Digest::SHA256.hexdigest([origin, actor, unit, scope].to_json)
  end

  def issue(reply)
    name = reply.dig('data', 'arquive') if reply.is_a?(Hash) && reply['data'].is_a?(Hash)
    invalid! unless name.is_a?(String) && name.match?(/\A[a-zA-Z0-9_-]{1,120}\.mp3\z/i)

    verifier.generate(name, expires_in: 10.minutes, purpose: @purpose)
  end

  def resolve(input)
    ref = input['arquive']
    invalid! unless ref.is_a?(String) && ref.bytesize.between?(1, 2048)
    file = verifier.verified(ref, purpose: @purpose)
    invalid! unless file
    input.merge('arquive' => file)
  end

  private

  def invalid!
    raise Pabx::Error, 'INVALID_REQUEST'
  end

  def verifier
    Rails.application.message_verifier('jrc-brd-speech-v1')
  end
end
