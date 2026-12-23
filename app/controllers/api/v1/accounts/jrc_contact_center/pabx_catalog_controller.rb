# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::PabxCatalogController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :prepare_catalog

  def show
    render json: base_payload.merge(@catalog.consult)
  end

  def local
    result = @catalog.call(unit_id: params.key?(:unit_id) ? destination_id(:unit_id) : nil)
    render json: base_payload.merge(result)
  end

  def review
    render json: base_payload.merge(@catalog.call(unit_id: destination_id(:unit_id), page: destination_id(:page)))
  end

  def sync
    result = @catalog.call(unit_id: destination_id(:unit_id), page: destination_id(:page), selection: selection)
    conflict! unless result[:state] == 'saved'
    render json: base_payload.merge(result)
  end

  def create
    snapshot = @catalog.consult
    conflict! unless snapshot[:state] == 'ok'
    source = snapshot.fetch(:items).find { |row| row[:id] == params[:remote_id] }
    conflict! unless source && !source[:local]
    JrcContactCenter::ConfigurationRevision.check_token!(source.fetch(:revision), params[:revision])

    writer = JrcContactCenter::ConfigurationWrite.new(account: Current.account, access: contact_center_access,
                                                       reauthorize: @catalog.method(:verify_write!))
    reference = "brd:queue:#{source.fetch(:id)}"
    target = destination_id(:unit_id)
    conflict! unless snapshot.fetch(:units).any? { |row| row[:id] == target }

    case params[:mode]
    when 'link' then link_queue(writer, snapshot, target, reference)
    when 'create' then create_queue(writer, source, target, reference)
    else raise ActionController::BadRequest
    end
    render json: base_payload.merge(state: 'saved', provider_applied: false)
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
    rows = params.require(:items)
    raise ActionController::BadRequest unless rows.is_a?(Array) && rows.size.between?(1, 50)

    rows.each_with_object({}) do |row, result|
      raise ActionController::BadRequest unless row.is_a?(ActionController::Parameters)

      id = row[:id]
      raise ActionController::BadRequest unless id.is_a?(String) && id.match?(/\A[1-9][0-9]{0,14}\z/) && !result.key?(id)

      result[id] = row[:revision]
    end
  end

  def destination_id(key)
    value = params.require(key).to_s
    raise ActionController::BadRequest unless value.match?(/\A[1-9][0-9]{0,17}\z/)

    value.to_i
  end

  def link_queue(writer, snapshot, unit_id, reference)
    id = destination_id(:queue_id)
    candidate = snapshot.fetch(:available).find { |row| row[:id] == id && row[:unit_id] == unit_id }
    conflict! unless candidate
    JrcContactCenter::ConfigurationRevision.check_token!(candidate[:revision], params[:local_revision])
    writer.update!(contact_center_access.queues, id, expected_revision: candidate.fetch(:revision)) { { external_ref: reference } }
  end

  def create_queue(writer, source, unit_id, reference)
    writer.create!(JrcContactCenter::Queue) do
      { unit_id: unit_id, code: "BRD-#{source.fetch(:id)}", name: source.fetch(:name), external_ref: reference,
        service_kind: 'voice', strategy: 'provider', status: 'inactive' }
    end
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end
end
