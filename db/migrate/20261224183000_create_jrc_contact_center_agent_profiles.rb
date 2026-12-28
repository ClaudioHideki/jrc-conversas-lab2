# frozen_string_literal: true

class CreateJrcContactCenterAgentProfiles < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_contact_center_agent_profiles do |t|
      t.bigint :account_id, null: false
      t.bigint :unit_id, null: false
      t.bigint :account_user_id, null: false
      t.bigint :team_id
      t.bigint :sip_credential_id
      t.boolean :enabled, null: false, default: false
      t.boolean :receive_calls, null: false, default: false
      t.boolean :accept_transfers, null: false, default: false
      t.string :participation, null: false, default: 'fixed'
      t.jsonb :scope_snapshot, null: false
      t.jsonb :skills, null: false, default: []
      t.integer :voice_capacity, null: false, default: 1
      t.integer :chat_capacity, null: false, default: 1
      t.string :notes, limit: 200
      t.timestamps
      t.index %i[account_id unit_id account_user_id], unique: true, name: 'cc_agent_unit_member'
      t.index :account_user_id
    end
    add_foreign_key :jrc_contact_center_agent_profiles, :account_users, column: [:account_user_id, :account_id],
                    primary_key: [:id, :account_id], name: 'cc_agent_profile_member_fk', on_delete: :cascade
    add_foreign_key :jrc_contact_center_agent_profiles, :jrc_contact_center_units, column: [:account_id, :unit_id],
                    primary_key: [:account_id, :id], name: 'cc_agent_profile_unit_fk', on_delete: :cascade
    add_foreign_key :jrc_contact_center_agent_profiles, :teams, on_delete: :nullify
    add_foreign_key :jrc_contact_center_agent_profiles, :sip_credentials, on_delete: :nullify
  end
end
