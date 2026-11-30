# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::RecordingActionTimelinesController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :private_response

  rescue_from JrcVoiceQuality::PersistenceError, JrcVoiceQuality::ConfigurationError, Pabx::Error, with: :source_unavailable

  def show
    raise ArgumentError unless request.request_parameters.empty? && (request.query_parameters.keys - %w[source page]).empty?

    reader = JrcContactCenter::RecordingActionTimeline.new(account: Current.account, member: Current.account_user,
                                                           source: params[:source], page: params.fetch(:page, 1))
    render json: reader.call(params[:recording_id])
  rescue ArgumentError
    render json: { error: 'invalid_recording_action_timeline_request' }, status: :unprocessable_entity
  end

  private

  def private_response
    response.headers['Cache-Control'] = 'private, no-store'
    response.headers['Pragma'] = 'no-cache'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end

  def source_unavailable
    render json: { error: 'recording_action_timeline_source_unavailable' }, status: :service_unavailable
  end
end
