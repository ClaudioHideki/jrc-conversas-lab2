# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::PabxCatalogController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :prepare_catalog

  def show
    render json: base_payload.merge(@catalog.consult)
  end

  def local
    unit_id = destination_id(:unit_id) if params.key?(:unit_id)
    result = @catalog.call(unit_id: unit_id, display_did: params[:display_did] == '1')
    render json: base_payload.merge(result)
  end

  def review
    result = @catalog.call(unit_id: destination_id(:unit_id), page: destination_id(:page),
                           include_routing: params[:include_routing] == '1', display_did: params[:display_did] == '1')
    render json: base_payload.merge(result)
  end

  def sync
    result = @catalog.call(unit_id: destination_id(:unit_id), page: destination_id(:page), selection: selection)
    conflict! unless result[:state] == 'saved'
    render json: base_payload.merge(result)
  end

  def create
    target = destination_id(:unit_id)
    items = queue_items
    importer = JrcContactCenter::PabxQueueImport.new(catalog: @catalog, context: pundit_user, access: contact_center_access)
    importer.call(target, items)
    render json: base_payload.merge(state: 'saved', unit_id: target, count: items.size, provider_applied: false)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    conflict!
  end

  private

  def prepare_catalog
    response.headers['Cache-Control'] = 'no-store'
    authorize_contact_center!(:configure?)
    resource = action_name == 'create' ? 'queues' : params[:id]
    service = %w[local review sync].include?(action_name) ? JrcContactCenter::PabxCatalogSync : JrcContactCenter::PabxCatalog
    @catalog = service.new(context: pundit_user, resource: resource)
  end

  def selection
    validated_rows(params.require(:items)).each_with_object({}) do |row, result|
      raise ActionController::BadRequest unless row.is_a?(ActionController::Parameters)

      id = row[:id]
      raise ActionController::BadRequest unless id.is_a?(String) && id.match?(/\A[1-9][0-9]{0,14}\z/) && !result.key?(id)

      result[id] = row[:revision]
    end
  end

  def destination_id(key, row = params)
    value = row.require(key).to_s
    raise ActionController::BadRequest unless value.match?(/\A[1-9][0-9]{0,17}\z/)

    value.to_i
  end

  def validated_rows(rows)
    raise ActionController::BadRequest unless rows.is_a?(Array) && rows.size.between?(1, 50)

    rows
  end

  def queue_items
    rows = params.key?(:items) ? validated_rows(params[:items]) : [params]
    items = rows.map { |row| queue_item(row) }
    ids = items.pluck(:queue_id).compact
    raise ActionController::BadRequest unless ids.uniq == ids && items.uniq { |item| item[:remote_id] }.size == items.size

    items
  end

  def queue_item(row)
    raise ActionController::BadRequest unless row.is_a?(ActionController::Parameters)

    id = row[:remote_id]
    raise ActionController::BadRequest unless id.is_a?(String) && id.match?(/\A[1-9]\d{0,14}\z/) && %w[link create].include?(row[:mode])

    item = { remote_id: id, revision: row[:revision] }
    return item if row[:mode] == 'create'

    item.merge(queue_id: destination_id(:queue_id, row), local_revision: row[:local_revision])
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end
end
