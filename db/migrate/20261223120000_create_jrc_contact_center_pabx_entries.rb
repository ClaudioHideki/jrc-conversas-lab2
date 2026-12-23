# frozen_string_literal: true

class CreateJrcContactCenterPabxEntries < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_contact_center_pabx_entries do |t|
      t.bigint :account_id, null: false
      t.bigint :unit_id, null: false
      t.string :origin, null: false
      t.string :resource, null: false
      t.string :external_id, null: false
      t.jsonb :scope_snapshot, null: false
      t.text :content, null: false
      t.timestamps
      t.index [:account_id, :origin, :resource, :external_id], unique: true, name: 'cc_pabx_entry_identity'
      t.index [:account_id, :unit_id, :resource], name: 'cc_pabx_entry_unit'
    end

    add_foreign_key :jrc_contact_center_pabx_entries, :accounts, on_delete: :cascade
    add_foreign_key :jrc_contact_center_pabx_entries, :jrc_contact_center_units, column: [:account_id, :unit_id],
                    primary_key: [:account_id, :id], name: 'cc_pabx_entry_unit_fk'
  end
end
