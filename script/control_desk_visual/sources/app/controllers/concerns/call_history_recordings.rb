# frozen_string_literal: true

module CallHistoryRecordings
  extend ActiveSupport::Concern

  included do
    before_action :private_recording_response, only: [:recording, :playback, :recording_metadata]
  end

  def recording
    authorize_recording!(:download)
    transmit_recording('attachment')
  end

  def playback
    authorize_recording!(:listen)
    transmit_recording('inline')
  end

  def transmit_recording(disposition)
    return hodu_recording(disposition) if params[:id].to_s.start_with?('hodu-')

    record = authorized_pabx_recording
    result = Pabx::Provider.new(Current.account.telephony_integration).recording(record)
    authorize_recording!(disposition == 'attachment' ? :download : :listen)
    authorized_pabx_recording
    send_data result[:body], type: result[:content_type], filename: "call-#{record.id}.audio", disposition: disposition
  end
  private :transmit_recording

  def recording_metadata
    authorize_recording!(:view)
    integration = Current.account.telephony_integration
    credential = Current.account.sip_credentials.find_by!(user: Current.user)
    authority = history_authority(integration, credential)
    payload = pabx_recording_metadata_payload(integration)
    authorize_recording!(:view)
    raise Pabx::Error, 'FORBIDDEN' unless current_history_authority?(integration, credential, authority)

    render json: payload
  end

  private

  def pabx_recording_metadata_payload(integration)
    record = Pabx::Access.new(account: Current.account, user: Current.user).records.find(params[:id])
    settings = Pabx::Settings.new(integration)
    { id: record.id, has_recording: record.has_recording?, recording_state: record.recording_state(settings) }
  end

  def authorized_pabx_recording
    record = Pabx::Access.new(account: Current.account, user: Current.user).records.find(params[:id])
    raise Pabx::Error, 'RECORDING_UNAVAILABLE' unless record.has_recording?

    record
  end

  def authorize_recording!(action)
    JrcContactCenter::RecordingAccess.authorize!(account: Current.account, user: Current.user, action: action)
  end

  def hodu_recording(disposition)
    integration = Current.account.telephony_integration
    credential = Current.account.sip_credentials.find_by(user: Current.user)
    raise Pabx::Error, 'FORBIDDEN' unless authorized_hodu_history?(credential, integration)

    url = authorized_hodu_recording_url(integration, credential)
    authority = history_authority(integration, credential)
    SafeFetch.fetch(url, max_bytes: 25.megabytes, require_https: true, allowed_content_type_prefixes: ['audio/']) do |audio|
      authorize_recording!(disposition == 'attachment' ? :download : :listen)
      raise Pabx::Error, 'FORBIDDEN' unless current_history_authority?(integration, credential, authority)

      send_data audio.tempfile.read, type: audio.content_type, filename: 'call.audio', disposition: disposition
    end
  rescue SafeFetch::Error, Hodupbx::CallHistoryService::Error
    raise Pabx::Error, 'RECORDING_UNAVAILABLE'
  end

  def authorized_hodu_recording_url(integration, credential)
    reference = params[:id].delete_prefix('hodu-')
    url = Hodupbx::RecordingReference.new(integration, credential).resolve(reference)
    raise Pabx::Error, 'RECORDING_UNAVAILABLE' if url.blank?

    url
  end

  def authorized_hodu_history?(credential, integration)
    credential&.history_available?(integration) && !Pabx::Settings.new(integration).enabled?
  end

  def history_authority(integration, credential)
    [credential.history_authorized_at, integration.history_scope_key, Pabx::Settings.new(integration).enabled?]
  end

  def current_history_authority?(integration, credential, authority)
    return false unless current_history_actor?

    credential.reload
    integration.reload
    credential.history_available?(integration) && history_authority(integration, credential) == authority
  rescue ActiveRecord::RecordNotFound
    false
  end

  def current_history_actor?
    Current.account.reload.active? && Current.user.reload.active_for_authentication? &&
      Current.account.account_users.exists?(user_id: Current.user.id)
  end

  def private_recording_response
    response.headers['Cache-Control'] = 'private, no-store'
    response.headers['Pragma'] = 'no-cache'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end
end
