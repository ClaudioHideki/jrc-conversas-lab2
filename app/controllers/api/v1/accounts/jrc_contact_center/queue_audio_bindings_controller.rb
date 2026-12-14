# frozen_string_literal: true

# Native local configuration only. Does not publish or claim a provider acknowledgement.
class Api::V1::Accounts::JrcContactCenter::QueueAudioBindingsController < Api::V1::Accounts::JrcContactCenter::BaseController
  wrap_parameters false

  before_action -> { response.headers['Cache-Control'] = 'no-store' }
  before_action -> { authorize_contact_center!(:configure?) }

  def show
    render json: base_payload.merge(item: bindings.show(params[:id]))
  end

  def update
    valid = request.request_parameters.keys == ['binding'] && params[:binding].respond_to?(:to_unsafe_h)
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless valid

    input = params.require(:binding).to_unsafe_h
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless input['queue_id'] == params[:id]

    render json: base_payload.merge(item: bindings.save!(input))
  end

  private

  def bindings
    @bindings ||= JrcContactCenter::QueueAudioBindings.new(context: pundit_user, unit_id: params.require(:unit_id))
  end
end
