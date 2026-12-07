# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::SupervisorController < Api::V1::Accounts::JrcContactCenter::BaseController
  def show
    authorize_contact_center!(:supervise?)
    render json: base_payload.merge(JrcContactCenter::SupervisorSnapshot.new(access: contact_center_access).call)
  end

  def extensions
    authorize_contact_center!(:supervise?)
    response.headers['Cache-Control'] = 'private, no-store'
    members = JrcContactCenter::SupervisedAgents.new(account: Current.account, supervisor: Current.account_user).relation.includes(:user)
    credentials = Current.account.sip_credentials.where(user_id: members.select(:user_id)).index_by(&:user_id)
    integration = Current.account.telephony_integration
    agents = members.order(:id).map do |member|
      credential = credentials[member.user_id]
      snapshot = JrcContactCenter::AgentStateSnapshot.new(account_user: member)
      {
        id: member.id.to_s, name: member.user.available_name, extension: credential&.extension,
        sip_enabled: credential&.configured? == true,
        state: snapshot.operational_state,
        history_available: credential&.history_available?(integration) == true
      }
    end
    render json: base_payload.merge(agents: agents)
  end
end
