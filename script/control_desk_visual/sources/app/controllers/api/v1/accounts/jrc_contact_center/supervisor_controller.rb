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
    coverage = JrcContactCenter::OrganizationalScope.new(account: Current.account, account_user: Current.account_user)
    history_allowed = !coverage.restricted?
    agents = members.order(:id).map { |member| agent_payload(member, credentials[member.user_id], integration, history_allowed) }
    render json: base_payload.merge(agents: reviewed_agents(agents))
  end

  private

  def reviewed_agents(agents)
    member = Current.account_user.reload
    scope = JrcContactCenter::SupervisedAgents.new(account: Current.account, supervisor: member).relation
    allowed = scope.ids.map(&:to_s).to_set
    member = current_supervisor!
    coverage = JrcContactCenter::OrganizationalScope.new(account: Current.account, account_user: member)
    history_allowed = !coverage.restricted?
    agents.select { |agent| allowed.include?(agent.fetch(:id)) }
          .map { |agent| agent.merge(history_available: history_allowed && agent.fetch(:history_available)) }
  rescue ActiveRecord::RecordNotFound
    raise Pundit::NotAuthorizedError
  end

  def current_supervisor!
    member = Current.account.account_users.find_by!(user: Current.user)
    policy = JrcContactCenter::ModulePolicy.new(pundit_user.merge(account_user: member), :contact_center)
    active = Current.account.reload.active? && Current.user.reload.active_for_authentication?
    raise Pundit::NotAuthorizedError unless active && policy.supervise?

    member
  rescue ActiveRecord::RecordNotFound
    raise Pundit::NotAuthorizedError
  end

  def agent_payload(member, credential, integration, history_allowed)
    snapshot = JrcContactCenter::AgentStateSnapshot.new(account_user: member)
    {
      id: member.id.to_s, name: member.user.available_name, extension: credential&.extension,
      sip_enabled: credential&.configured? == true, state: snapshot.operational_state,
      history_available: history_allowed && credential&.history_available?(integration) == true
    }
  end
end
