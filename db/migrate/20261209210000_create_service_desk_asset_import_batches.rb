# frozen_string_literal: true

class CreateServiceDeskAssetImportBatches < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_service_desk_asset_import_batches do |t|
      t.references :account, null: false, foreign_key: true, index: false
      t.references :unit, null: false, foreign_key: { to_table: :jrc_service_desk_units }, index: false
      t.string :filename, null: false, limit: 255
      t.string :digest, null: false, limit: 64
      t.jsonb :result, null: false, default: {}
      t.datetime :reversed_at
      t.timestamps
      t.index %i[account_id unit_id id], name: 'jrc_sd_asset_import_batch_scope'
    end

    add_reference :jrc_service_desk_operational_resources, :asset_import_batch,
                  foreign_key: { to_table: :jrc_service_desk_asset_import_batches }, index: { name: 'jrc_sd_resource_import_batch' }
  end
end
