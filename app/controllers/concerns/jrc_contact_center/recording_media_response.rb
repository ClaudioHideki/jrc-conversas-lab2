# frozen_string_literal: true

# Existing private media response and revision calculation, shared without widening authority.
module JrcContactCenter::RecordingMediaResponse
  private

  def send_private_media(current, call, result, type, disposition)
    headers = { 'X-Jrc-Recording-Account' => Current.account.id.to_s,
                'X-Jrc-Recording-Id' => current.id.to_s, 'X-Jrc-Recording-Call' => call.id.to_s,
                'X-Jrc-Recording-Revision' => recording_revision(current, call),
                'X-Jrc-Recording-Content-Sha256' => Digest::SHA256.hexdigest(result.fetch(:body)) }
    response.headers.merge!(headers)
    extension = ::Api::V1::Accounts::JrcContactCenter::RecordingsController::MEDIA_EXTENSIONS.fetch(type)
    send_data result.fetch(:body), type: type, filename: "call-#{current.id}.#{extension}", disposition: disposition
  end

  def recording_revision(record, call)
    fields = %w[external_unique_id recording_reference synced_at provider external_tenant extension]
    source = Current.account.telephony_integration
    values = [record.id, record.attributes.slice(*fields), call.id, call.current_unit_id, call.current_queue_id,
              source.id, Pabx::Settings.new(source).fingerprint]
    key = Rails.application.key_generator.generate_key('jrc_cc_recording_source', 32)
    OpenSSL::HMAC.hexdigest('SHA256', key, values.to_json)
  end
end
