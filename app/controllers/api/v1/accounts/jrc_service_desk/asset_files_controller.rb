# frozen_string_literal: true

class Api::V1::Accounts::JrcServiceDesk::AssetFilesController < Api::V1::Accounts::JrcServiceDesk::OperationsController
  def index
    row = asset
    authorize row, :show?
    files = row.asset_files.includes(:blob).order(:id).map do |file|
      { id: file.id.to_s, field: file.blob.metadata.fetch('asset_field'), filename: file.filename.to_s,
        ready: ::JrcServiceDesk::AttachmentScanner.clean?(file.blob) }
    end
    render json: base_payload.merge(items: files)
  end

  def create
    row = asset
    authorize row, :update?
    values = body_values(%w[field file])
    key = values.fetch('field')
    descriptor = ::JrcServiceDesk::InteractionAttachments.prepare([values.fetch('file')]).sole
    attachment_id = row.with_lock do
      raise ArgumentError if row.state == 'retired' || !row.asset_category
      category = row.asset_category.reload
      raise ArgumentError unless category.field_definitions.any? do |field|
        field['key'] == key && field['type'] == 'attachment' && field['active'] != false
      end
      raise ArgumentError, 'Asset attachment limit reached' if row.asset_files.count >= 30

      row.asset_files.attach(descriptor.except(:sha256).merge(metadata: descriptor[:metadata].merge(asset_field: key)))
      file = row.asset_files_attachments.order(:id).last!
      Audited::Audit.create!(auditable: row, associated: row.unit, user: Current.user, action: 'update',
                             audited_changes: { 'asset_file_added' => file.id }, request_uuid: SecureRandom.uuid)
      file.id
    end
    ::JrcServiceDesk::AssetFileScanJob.perform_later(attachment_id)
    render json: base_payload, status: :created
  end

  def show
    row = asset
    authorize row, :show?
    file = row.asset_files.find(::JrcServiceDesk::Input.id(params[:attachment_id]))
    bytes = ::JrcServiceDesk::AttachmentScanner.download(file.blob)
    response.headers['Cache-Control'] = 'private, no-store'
    send_data bytes, filename: file.filename.to_s, disposition: 'attachment', type: 'application/octet-stream'
  rescue ::JrcServiceDesk::AttachmentScanError, ActiveStorage::FileNotFoundError
    head :conflict
  end

  private

  def asset
    policy_scope(::JrcServiceDesk::OperationalResource).where(resource_kind: 'asset').find(::JrcServiceDesk::Input.id(params[:resource_id]))
  end
end
