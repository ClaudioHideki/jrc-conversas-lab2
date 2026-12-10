# frozen_string_literal: true

class Api::V1::Accounts::JrcServiceDesk::AssetImportsController < Api::V1::Accounts::JrcServiceDesk::OperationsController
  def preview
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = body_values(%w[unit_id file])
    render json: base_payload.merge(command.preview(unit_id: values.fetch('unit_id'), upload: values.fetch('file')))
  end

  def import_jrc
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = body_values(%w[unit_id file reconcile])
    result = command.import_jrc(unit_id: values.fetch('unit_id'), upload: values.fetch('file'), reconcile: values['reconcile'] == 'true')
    render json: base_payload.merge(result)
  end

  def confirm
    execute_mapping(:confirm)
  end

  def review
    execute_mapping(:review)
  end

  def execute_mapping(operation)
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = body_values(%w[unit_id file digest mappings])
    mappings = JSON.parse(values.fetch('mappings'))
    result = command.public_send(operation, unit_id: values.fetch('unit_id'), upload: values.fetch('file'),
                                           digest: values.fetch('digest'), mappings: mappings)
    render json: base_payload.merge(result)
  rescue JSON::ParserError
    raise ArgumentError, 'Invalid spreadsheet mapping'
  end
  private :execute_mapping

  def batches
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = ::JrcServiceDesk::Input.attributes(query_values, %w[unit_id])
    render json: base_payload.merge(command.batches(unit_id: values.fetch('unit_id')))
  end

  def reverse
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = body_values(%w[unit_id])
    batch = command.reverse(unit_id: values.fetch('unit_id'), batch_id: params[:batch_id])
    render json: base_payload.merge(unit_id: values.fetch('unit_id').to_s, batch: batch)
  end

  private

  def command
    ::JrcServiceDesk::AssetImport.new(user_context: pundit_user)
  end
end
