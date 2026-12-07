class Hodupbx::RecordingReference
  def initialize(integration, credential)
    @integration = integration
    @credential = credential
  end

  def issue(call)
    return if call[:started_at].blank? || call[:recording_url].blank?

    token = verifier.generate([scope, call[:started_at], fingerprint(call)], purpose: :hodu_recording, expires_in: 15.minutes)
    Base64.urlsafe_encode64(token, padding: false)
  end

  def resolve(reference)
    data = verifier.verified(Base64.urlsafe_decode64(reference), purpose: :hodu_recording)
    raise Pabx::Error, 'RECORDING_UNAVAILABLE' unless data && data.first == scope

    date = Time.zone.parse(data[1]).to_date
    result = Hodupbx::CallHistoryService.new(integration: @integration, extension: @credential.history_extension,
                                            authorized_since: @credential.history_authorized_at, start_date: date, end_date: date).call
    call = result[:calls].find { |row| fingerprint(row) == data[2] }
    call&.fetch(:recording_url)
  rescue ArgumentError
    raise Pabx::Error, 'RECORDING_UNAVAILABLE'
  end

  private

  def scope
    [@credential.account_id, @credential.user_id, @credential.history_extension, @credential.history_authorized_at.iso8601(6)]
  end

  def fingerprint(call)
    Digest::SHA256.hexdigest(call.to_json)
  end

  def verifier
    Rails.application.message_verifier('hodu_call_recording')
  end
end
