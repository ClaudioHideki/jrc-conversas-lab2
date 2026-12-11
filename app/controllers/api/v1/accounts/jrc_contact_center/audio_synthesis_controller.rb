# frozen_string_literal: true

# Capabilities and durable generation for the existing institutional-audio wizard.
# Configuration authority and current unit coverage never imply an AI-admin grant.
class Api::V1::Accounts::JrcContactCenter::AudioSynthesisController < Api::V1::Accounts::JrcContactCenter::BaseController
  wrap_parameters false

  before_action -> { response.headers['Cache-Control'] = 'no-store' }
  before_action -> { authorize_contact_center!(:configure?) }
  rescue_from JrcAi::SpeechSynthesis::Error, with: :render_speech_error

  def configuration
    access = JrcContactCenter::AudioLibraryAccess.new(context: pundit_user)
    descriptor = access.transaction do
      unit = access.unit(params.require(:unit_id))
      JrcAi::SpeechSynthesis::Configuration.new(account: access.account).call.descriptor.merge(unit_id: unit.id.to_s)
    end
    render json: base_payload.merge(item: descriptor, provider_call_performed: false)
  end

  def show
    synthesis_access.transaction do
      record = synthesis_access.find!(unit_id: params.require(:unit_id), key: params[:institutional_speech_key])
      render json: base_payload.merge(item: JrcContactCenter::AudioSynthesisPresenter.call(record))
    end
  end


  def create
    validate_body!(%w[unit_id institutional_speech_key institutional_speech_parameters])
    input = params.require(:institutional_speech_parameters)
    raise JrcAi::SpeechSynthesis::Error, :speech_input_invalid unless input.respond_to?(:to_unsafe_h)

    record = JrcContactCenter::AudioSynthesisGeneration.new(context: pundit_user).call(
      unit_id: params.require(:unit_id), key: params.require(:institutional_speech_key),
      parameters: input.to_unsafe_h
    )
    status = record.state == 'processing' ? :accepted : :ok
    render json: base_payload.merge(item: JrcContactCenter::AudioSynthesisPresenter.call(record)), status: status
  end

  def destroy
    record = JrcContactCenter::AudioSynthesisReceipts.new(access: synthesis_access).cancel!(
      unit_id: params.require(:unit_id), key: params[:institutional_speech_key]
    )
    render json: base_payload.merge(item: JrcContactCenter::AudioSynthesisPresenter.call(record))
  end

  def preview
    bytes = JrcContactCenter::AudioSynthesisBytes.new(access: synthesis_access).call(
      unit_id: params.require(:unit_id), key: params[:institutional_speech_key]
    )
    send_data bytes, type: 'audio/wav', disposition: 'inline', filename: 'nico-message.wav'
  end

  def save
    validate_body!(%w[unit_id asset asset_id expected_revision])
    version = JrcContactCenter::AudioSynthesisSave.new(context: pundit_user).call(
      unit_id: params.require(:unit_id), key: params[:institutional_speech_key], attributes: params[:asset],
      asset_id: params[:asset_id], expected: params[:expected_revision]
    )
    library = synthesis_access.library
    render json: base_payload.merge(item: JrcContactCenter::AudioLibraryPresenter.asset(library.asset(version.audio_asset_id)),
                                    received_version: JrcContactCenter::AudioLibraryPresenter.version(version)), status: :created
  end

  private

  def synthesis_access
    @synthesis_access ||= JrcContactCenter::AudioSynthesisAccess.new(context: pundit_user)
  end

  def validate_body!(keys)
    return if (request.request_parameters.keys - keys).empty?

    raise JrcContactCenter::OperationError, 'invalid_institutional_audio'
  end

  def render_speech_error(error)
    render json: base_payload.merge(error: error.code), status: :unprocessable_entity
  end
end
