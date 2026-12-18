# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::RecordingInternalSharesController < Api::V1::Accounts::JrcContactCenter::BaseController
  wrap_parameters false
  before_action -> { response.headers['Cache-Control'] = 'private, no-store' }

  def create
    authorize_contact_center!(:recordings_share?)
    valid = (request.request_parameters.keys - %w[call_session_id request_id]).empty?
    raise JrcContactCenter::OperationError, 'invalid_recording_share' unless valid

    service = JrcContactCenter::RecordingInternalShare.new(account: Current.account, member: Current.account_user)
    result = service.call(recording_id: params[:recording_id], call_session_id: params[:call_session_id], request_id: params[:request_id])
    render json: base_payload.merge(result)
  end
end
