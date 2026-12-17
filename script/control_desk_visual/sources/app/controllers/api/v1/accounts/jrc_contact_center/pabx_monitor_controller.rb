# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::PabxMonitorController < Api::V1::Accounts::JrcContactCenter::BaseController
  def show
    authorize_account_monitor!
    response.headers['Cache-Control'] = 'no-store'
    snapshot = Pabx::MonitorSnapshot.new(Current.account).call
    authorize_account_monitor!
    render json: base_payload.merge(snapshot)
  rescue Pabx::Error
    render json: base_payload.merge(error: 'pabx_unavailable'), status: :service_unavailable
  end

  private

  def authorize_account_monitor!
    Current.account_user.reload
    access = JrcContactCenter::AccessScope.new(user_context: pundit_user)
    corporate = JrcContactCenter::OrganizationalScope.new(account: Current.account, account_user: Current.account_user)
    active = Current.account.reload.active? && Current.user.reload.active_for_authentication?
    allowed = active && access.policy.access? && access.full_access? && !corporate.restricted?
    raise Pundit::NotAuthorizedError unless allowed
  rescue ActiveRecord::RecordNotFound
    raise Pundit::NotAuthorizedError
  end
end
