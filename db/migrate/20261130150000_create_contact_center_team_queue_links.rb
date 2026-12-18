# frozen_string_literal: true

# Explicit local organization only. No agent, permission or PABX command is created.
class CreateContactCenterTeamQueueLinks < ActiveRecord::Migration[7.1]
  def up
    create_table :jrc_contact_center_team_queue_links do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :team, null: false
      t.references :queue, null: false
      t.timestamps
    end

    add_foreign_key :jrc_contact_center_team_queue_links, :teams,
                    column: %i[team_id account_id], primary_key: %i[id account_id], on_delete: :cascade
    add_foreign_key :jrc_contact_center_team_queue_links, :jrc_contact_center_queues,
                    column: %i[account_id queue_id], primary_key: %i[account_id id]
    add_index :jrc_contact_center_team_queue_links, %i[team_id queue_id], unique: true, name: 'cc_team_queue_link_identity'
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Preserve explicit team queue links and audit history; use a separately reviewed rollback'
  end
end
