# frozen_string_literal: true

class AddEvidenceToCultureConfirmations < ActiveRecord::Migration[7.1]
  def change
    add_column :jrc_culture_versions, :evidence_mode, :string, default: 'signature', null: false
    add_reference :jrc_culture_participations, :document_photo_blob, index: { name: 'idx_culture_participation_photo' }, foreign_key: { to_table: :active_storage_blobs }
  end
end
