# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::AudioQueueUsagesController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action -> { response.headers['Cache-Control'] = 'no-store' }
  before_action -> { authorize_contact_center!(:configure?) }

  def show
    usages = JrcContactCenter::AudioQueueUsages.new(context: pundit_user, asset_id: params[:audio_asset_id])
    records = search_records(usages.relation, fields: ['name']).order(:name, :id)
    pagination!
    render json: list_payload(records) { |queue| usages.present(queue) }.merge(coverage(usages.asset))
  end

  private

  def pagination!
    params[:page] = 1 if params[:page].blank?
    params[:per_page] = params.fetch(:per_page, 10).to_i.clamp(1, 20)
  end

  def coverage(asset)
    { audio_asset_id: asset.id.to_s, unit_id: asset.unit_id.to_s,
      coverage: 'current_local_queue_bindings_only', provider_configuration_verified: false }
  end
end
