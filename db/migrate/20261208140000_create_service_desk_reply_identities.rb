class CreateServiceDeskReplyIdentities < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_service_desk_reply_identities do |table|
      table.bigint :account_id, null: false
      table.bigint :unit_id, null: false
      table.bigint :ticket_id, null: false
      table.bigint :requester_id, null: false
      table.bigint :recipient_id, null: false
      table.bigint :inbox_id, null: false
      table.bigint :conversation_id
      table.bigint :confirmed_by_membership_id, null: false
      table.bigint :revoked_by_membership_id
      table.string :channel, null: false
      table.string :address, null: false
      table.jsonb :scope_snapshot, null: false
      table.string :fingerprint, null: false
      table.string :origin, null: false
      table.text :reason, null: false
      table.datetime :revoked_at
      table.text :revocation_reason
      table.timestamps

      table.index %i[ticket_id inbox_id], unique: true, where: 'revoked_at IS NULL', name: 'sd_reply_identity_active_inbox'
      table.index %i[account_id unit_id ticket_id], name: 'sd_reply_identity_ticket_scope'
      table.check_constraint "channel IN ('whatsapp', 'email')", name: 'sd_reply_identity_channel'
      table.check_constraint "(revoked_at IS NULL) = (revoked_by_membership_id IS NULL) AND " \
                             "(revoked_at IS NULL) = (revocation_reason IS NULL)", name: 'sd_reply_identity_revoke_complete'
    end
    add_foreign_key :jrc_service_desk_reply_identities, :jrc_service_desk_tickets,
                    column: %i[account_id unit_id ticket_id], primary_key: %i[account_id unit_id id], name: 'sd_reply_identity_ticket_fk'
  end
end
