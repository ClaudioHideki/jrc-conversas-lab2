# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::AudioCatalogRetirementsController < Api::V1::Accounts::JrcContactCenter::BaseController
  wrap_parameters false
  before_action -> { authorize_contact_center!(:configure?) }
  before_action -> { response.headers['Cache-Control'] = 'private, no-store' }

  def create
    id = request.path_parameters[:audio_asset_id] || request.path_parameters['audio_asset_id']
    id ? retire_one(id) : retire_selection
  end

  private

  def retire_one(id)
    validate_body!(%w[expected_revision reviewed])
    result = service.call(asset_id: id, expected: params[:expected_revision], reviewed: params[:reviewed])
    item = JrcContactCenter::AudioLibraryPresenter.asset(result.fetch(:asset))
    render json: preservation.merge(item: item, replayed: result.fetch(:replayed)),
           status: result.fetch(:replayed) ? :ok : :created
  end

  def retire_selection
    validate_body!(%w[unit_id items reviewed])
    results = service.call_many(unit_id: params[:unit_id], items: request.request_parameters['items'], reviewed: params[:reviewed])
    replayed = results.all? { |row| row.fetch(:replayed) }
    items = results.map { |row| JrcContactCenter::AudioLibraryPresenter.asset(row.fetch(:asset)) }
    render json: preservation.merge(unit_id: items.first.fetch('unit_id'), items: items, replayed: replayed), status: replayed ? :ok : :created
  end

  def preservation
    base_payload.merge(files_preserved: true, references_preserved: true, provider_applied: false)
  end

  def service
    JrcContactCenter::AudioCatalogRetirements.new(context: pundit_user)
  end

  def validate_body!(keys)
    raise JrcContactCenter::OperationError, 'invalid_institutional_audio' unless (request.request_parameters.keys - keys).empty?
  end
end
