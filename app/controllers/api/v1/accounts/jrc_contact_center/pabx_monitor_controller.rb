# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::PabxMonitorController < Api::V1::Accounts::JrcContactCenter::BaseController
  def show
    authorize_contact_center!
    raise Pundit::NotAuthorizedError unless contact_center_access.full_access?

    response.headers['Cache-Control'] = 'no-store'
    render json: base_payload.merge(Pabx::MonitorSnapshot.new(Current.account).call)
  rescue Pabx::Error
    render json: base_payload.merge(error: 'pabx_unavailable'), status: :service_unavailable
  end
end
