# frozen_string_literal: true

class CreateJrcContactCenterPabxPublications < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_contact_center_pabx_publications do |t|
      t.bigint :account_id, null: false
      t.bigint :unit_id, null: false
      t.bigint :actor_id, null: false
      t.string :origin, null: false
      t.string :resource, null: false
      t.string :operation, null: false
      t.string :target, null: false
      t.string :external_id
      t.string :revision, null: false
      t.string :state, null: false
      t.jsonb :scope_snapshot, null: false
      t.text :plan, null: false
      t.timestamps
      t.index [:account_id, :revision], unique: true, name: 'cc_brd_publication_once'
      t.index [:account_id, :origin, :resource, :target], name: 'cc_brd_publication_target'
      t.index [:account_id, :unit_id, :resource], name: 'cc_brd_publication_unit'
    end
    add_foreign_key :jrc_contact_center_pabx_publications, :accounts, on_delete: :cascade
    add_foreign_key :jrc_contact_center_pabx_publications, :jrc_contact_center_units, column: [:account_id, :unit_id],
                    primary_key: [:account_id, :id], name: 'cc_brd_publication_unit_fk'
  end
end
