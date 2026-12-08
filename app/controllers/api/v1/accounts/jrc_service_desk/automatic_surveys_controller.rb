# frozen_string_literal: true

class Api::V1::Accounts::JrcServiceDesk::AutomaticSurveysController < Api::V1::Accounts::JrcServiceDesk::OperationsController
  before_action :authorize_settings

  def show
    render json: base_payload.merge(settings.present)
  end

  def update
    values = body_values(%w[enabled definition_id channel inbox_ids version])
    render json: base_payload.merge(settings.save!(values))
  end

  def company_policy
    render json: base_payload.merge(settings.policy!(params[:company_id]))
  end

  def update_company_policy
    values = body_values(%w[transactional approval_reference])
    render json: base_payload.merge(settings.save_policy!(params[:company_id], values))
  end

  def links
    render json: base_payload.merge(items: settings.links(query_values['ticket_id']))
  end

  def revoke_link
    settings.revoke!(params[:survey_id])
    head :no_content
  end

  def retry_link
    settings.retry!(params[:survey_id])
    head :accepted
  end

  private

  def authorize_settings
    authorize :module, :settings?, policy_class: ::JrcServiceDesk::ModulePolicy
  end

  def settings
    @settings ||= ::JrcServiceDesk::AutomaticSurveySettings.new(pundit_user, params[:unit_id])
  end
end
