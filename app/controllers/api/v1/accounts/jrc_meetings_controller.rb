require 'base64'

class Api::V1::Accounts::JrcMeetingsController < Api::V1::Accounts::BaseController
  before_action :authorize_meet_agent!
  before_action :prevent_cache
  before_action :validate_minutes_ids!, only: [:minutes_recordings, :show_minutes, :create_minutes, :minutes_pdf]

  rescue_from JrcMeet::Client::Error do |error|
    render json: { code: error.message }, status: error.status
  end

  def index
    render json: meet.list
  end

  def create
    input = params.permit(:request_id, :room_name, :access_code, :allow_guest_start)
    return render json: { code: 'INVALID_INPUT' }, status: :bad_request unless valid_creation?(input)

    render json: meet.create(input.to_h.symbolize_keys), status: :created
  end

  def update
    return render json: { code: 'INVALID_ID' }, status: :bad_request unless uuid?(params[:id])

    input = params.permit(:room_name, :access_code)
    name = input[:room_name]
    return render json: { code: 'INVALID_INPUT' }, status: :bad_request unless name.is_a?(String) && name.strip.size.between?(2, 120)
    if params.key?(:access_code) && !(input[:access_code].is_a?(String) && input[:access_code].match?(/\A(?:[0-9]{4,12})?\z/))
      return render json: { code: 'INVALID_INPUT' }, status: :bad_request
    end

    render json: meet.update(params[:id], input.to_h.symbolize_keys)
  end

  def destroy
    return render json: { code: 'INVALID_ID' }, status: :bad_request unless uuid?(params[:id])

    render json: meet.archive(params[:id])
  end

  def moderator_invite
    return render json: { code: 'INVALID_ID' }, status: :bad_request unless uuid?(params[:id])

    action =
      case request.method
      when 'PATCH' then 'moderator-pin'
      when 'DELETE' then 'moderator-revoke'
      else 'moderator-link'
      end
    fields = params.permit(:moderator_pin).to_h.symbolize_keys if request.patch?
    render json: meet.moderator_invite(params[:id], action, fields || {})
  end

  def start
    id = params[:id].to_s
    return render json: { code: 'INVALID_ID' }, status: :bad_request unless uuid?(id)

    render json: meet.start(id).slice('moderator_url')
  end

  def minutes_recordings
    render json: meet.minutes_recordings(params[:id])
  end

  def show_minutes
    render json: meet.minutes(params[:id], params[:record_id])
  end

  def create_minutes
    return render json: { code: 'CONFIRMATION_REQUIRED' }, status: :bad_request unless params[:confirmed] == true

    render json: meet.generate_minutes(params[:id], params[:record_id])
  end

  def minutes_pdf
    pdf = Base64.strict_decode64(meet.minutes_pdf(params[:id], params[:record_id]).fetch('pdf'))
    raise JrcMeet::Client::Error.new('MEET_UNAVAILABLE', 503) unless pdf.start_with?('%PDF-')

    send_data pdf, type: 'application/pdf', disposition: 'attachment', filename: "JRC-Meet-Ata-#{params[:record_id]}.pdf"
  rescue ArgumentError, KeyError
    raise JrcMeet::Client::Error.new('MEET_UNAVAILABLE', 503)
  end

  private

  def validate_minutes_ids!
    return if uuid?(params[:id]) && (action_name == 'minutes_recordings' || params[:record_id].to_s.match?(/\A[a-zA-Z0-9_-]{1,160}\z/))

    render json: { code: 'INVALID_ID' }, status: :bad_request
  end

  def authorize_meet_agent!
    unless Current.user && Current.account_user && !authenticate_by_access_token? && JrcMeet::Client.enabled_for?(Current.account.id)
      return head :forbidden
    end
    return if request.get?

    token = request.headers['access-token']
    return if token.present? && Current.user.valid_token?(token, request.headers['client'].presence || 'default')
    return if request.origin == request.base_url


    head :forbidden
  end

  def prevent_cache
    response.headers['Cache-Control'] = 'no-store'
  end

  def valid_creation?(input)
    uuid?(input[:request_id]) && input[:room_name].is_a?(String) && input[:room_name].strip.size.between?(2, 120) &&
      input[:access_code].is_a?(String) && input[:access_code].match?(/\A(?:[0-9]{4,12})?\z/) &&
      [true, false].include?(input[:allow_guest_start])
  end

  def uuid?(value)
    value.is_a?(String) && value.match?(/\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z/i)
  end

  def meet
    @meet ||= JrcMeet::Client.new(account: Current.account, user: Current.user)
  end
end
