# frozen_string_literal: true

class JrcServiceDesk::AssetFileScanJob < ApplicationJob
  queue_as :low

  def perform(attachment_id)
    file = ActiveStorage::Attachment.find_by(id: attachment_id, record_type: 'JrcServiceDesk::OperationalResource', name: 'asset_files')
    return unless file

    blob = file.blob
    blob.with_lock do
      next if JrcServiceDesk::AttachmentScanner.clean?(blob) || blob.metadata['service_desk_scan_state'] == 'infected'

      blob.update!(metadata: blob.metadata.merge(JrcServiceDesk::AttachmentScanner.new.scan(blob)))
    end
  end
end
