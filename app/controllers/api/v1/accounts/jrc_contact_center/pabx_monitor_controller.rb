# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::PabxMonitorController < Api::V1::Accounts::JrcContactCenter::BaseController
  def show
    source = monitor_source
    response.headers['Cache-Control'] = 'no-store'
    snapshot = source ? Pabx::BrdLive.new(Current.account.telephony_integration).call : Pabx::MonitorSnapshot.new(Current.account).call
    raise Pundit::NotAuthorizedError unless source == monitor_source

    render json: base_payload.merge(snapshot)
  rescue Pabx::Error
    render json: base_payload.merge(error: 'pabx_unavailable'), status: :service_unavailable
  end

  private

  def monitor_source
    Current.account_user.reload
    access = JrcContactCenter::AccessScope.new(user_context: pundit_user)
    corporate = JrcContactCenter::OrganizationalScope.new(account: Current.account, account_user: Current.account_user)
    active = Current.account.reload.active? && Current.user.reload.active_for_authentication?
    allowed = active && access.policy.access? && access.full_access? && !corporate.restricted?
    raise Pundit::NotAuthorizedError unless allowed
    return unless access.policy.administer? && access.policy.configure? && ENV['JRC_BRD_READ_ACCOUNT_ID'] == Current.account.id.to_s
    return if JrcContactCenter::ModuleAccess.blocked?(Current.account_user, 'pabx')

    integration = Current.account.telephony_integration
    return unless integration && Pabx::Settings.new(integration).enabled?

    [integration.id, Pabx::Settings.new(integration).fingerprint]
  rescue ActiveRecord::RecordNotFound
    raise Pundit::NotAuthorizedError
  end
end
