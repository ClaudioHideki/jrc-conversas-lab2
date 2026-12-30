# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::BrdOperationsController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :prepare_suite
  rescue_from Pabx::Error, with: :unavailable

  def index
    render json: base_payload.merge(@suite.index(params.key?(:unit_id) ? unit_id : nil))
  end

  def login
    data = session_params(:password, :two_factor_code)
    result = @suite.connect_operator(unit_id, password: data[:password], code: data[:two_factor_code])
    render json: base_payload.merge(result)
  end

  def disconnect
    data = session_params(:operator_session)
    @suite.disconnect_operator(unit_id, data[:operator_session])
    head :no_content
  end

  def create
    operation = params.require(:operation)
    raise ActionController::BadRequest unless operation.is_a?(String)

    result = if params.key?(:receipt_id)
               reconcile(operation)
             else
               @suite.execute(operation, unit_id, attributes(operation), confirmation,
                              operator_code: params[:two_factor_code], operator_session: request.request_parameters['operator_session'])
             end
    render json: base_payload.merge(result)
  end

  private

  def session_params(*keys)
    raise ActionController::BadRequest unless request.media_type == 'application/json' && request.query_parameters.empty?

    params.slice(:unit_id, *keys).permit(:unit_id, *keys)
  end

  def reconcile(operation)
    id = params.require(:receipt_id).to_s
    raise ActionController::BadRequest if params.key?(:confirmation) || params.key?(:brd_input) || !id.match?(/\A[1-9]\d{0,17}\z/)

    @suite.reconcile(operation, unit_id, id.to_i)
  end

  def prepare_suite
    response.headers['Cache-Control'] = 'no-store'
    authorize_contact_center!(:configure?)
    @suite = JrcContactCenter::BrdSuite.new(context: pundit_user, browser_id: request.headers['client'])
  end

  def unit_id
    value = params.require(:unit_id).to_s
    raise ActionController::BadRequest unless value.match?(/\A[1-9]\d{0,17}\z/)

    value.to_i
  end

  def attributes(id)
    raw = params.fetch(:brd_input, ActionController::Parameters.new)
    raise ActionController::BadRequest unless raw.is_a?(ActionController::Parameters) && raw.to_s.bytesize <= 180_000

    fields = Pabx::BrdOperations.new(id).describe.fetch('fields')
    allowed = fields.map do |key, kind|
      case kind
      when 'array' then { key => [] }
      when 'object' then { key => {} }
      else key
      end
    end
    clean = raw.permit(*allowed)
    raise ActionController::BadRequest unless clean.keys.sort == raw.keys.sort

    clean.to_h.deep_stringify_keys
  end

  def confirmation
    return unless params.key?(:confirmation)

    data = params.require(:confirmation)
    raise ActionController::BadRequest unless data.is_a?(ActionController::Parameters) && data[:confirm] == true

    data.permit(:revision, :expires, :nonce).to_h.stringify_keys
  end

  def unavailable(error)
    status = case error.code
             when 'RATE_LIMITED' then action_name == 'login' ? :too_many_requests : :bad_gateway
             when 'INVALID_REQUEST', 'FORBIDDEN', 'OPERATOR_SESSION_EXPIRED' then :unprocessable_entity
             else :bad_gateway
             end
    render json: base_payload.merge(error: error.code), status: status
  end
end
