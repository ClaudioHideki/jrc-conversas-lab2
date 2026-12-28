# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::AgentProfilesController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action { response.headers['Cache-Control'] = 'no-store' }
  rescue_from ActiveRecord::RecordInvalid, with: :invalid_profile
  rescue_from ActiveRecord::RecordNotUnique, with: :conflict

  def index
    render json: base_payload.merge(directory.list)
  end

  def create
    persist(nil)
  end

  def update
    persist(params.require(:id))
  end

  private

  def directory
    authorize_contact_center!(:configure?)
    service = JrcContactCenter::AgentDirectory.new(context: pundit_user)
    service.select_unit!(params.require(:unit_id))
    service
  end

  def persist(id)
    saved_id = JrcContactCenter::AuthorityTransaction.call(account: Current.account, member: Current.account_user) do
      directory.save!(id, attributes, params[:expected_revision])
    end
    render json: base_payload.merge(id: saved_id, unit_id: params[:unit_id].to_s), status: id ? :ok : :created
  end

  def attributes
    input = params.require(:agent_profile)
    raise ActionController::BadRequest unless input.is_a?(ActionController::Parameters)

    data = input.permit(:account_user_id, :team_id, :sip_credential_id, :enabled, :receive_calls, :accept_transfers,
                        :participation, :notes, :voice_capacity, :chat_capacity, skills: [])
    raise ActionController::BadRequest unless data.keys.sort == input.keys.sort && data[:account_user_id].is_a?(Integer)
    raise ActionController::BadRequest unless %i[enabled receive_calls accept_transfers].all? { |k| [true, false].include?(data[k]) }
    raise ActionController::BadRequest unless %i[voice_capacity chat_capacity].all? { |k| data[k].is_a?(Integer) }
    raise ActionController::BadRequest unless %i[team_id sip_credential_id].all? { |k| data[k].nil? || data[k].is_a?(Integer) }

    data.to_h.stringify_keys
  end

  def invalid_profile
    render json: base_payload.merge(error: 'invalid_agent_profile'), status: :unprocessable_entity
  end

  def conflict
    render json: base_payload.merge(error: 'agent_already_configured'), status: :conflict
  end
end
