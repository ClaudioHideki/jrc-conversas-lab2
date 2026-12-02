# frozen_string_literal: true

require 'digest'

# Empty technical delivery receipts only. No historical backfill, grants,
# activation, inbox writes or provider operations during installation.
class CreateContactCenterEndingNotificationDeliveries < ActiveRecord::Migration[7.1]
  TABLE = :jrc_contact_center_ending_notification_deliveries
  SQL = 'db/functions/20261202010000_contact_center_ending_notification_deliveries.sql'
  SQL_SHA256 = '59f6cdc83e2d8658456926454516ddd3c38417becc9f69d1319c3b32372c0e07'.freeze

  def up
    source = File.binread(Rails.root.join(SQL))
    raise 'Ending notification schema source identity mismatch' unless Digest::SHA256.hexdigest(source) == SQL_SHA256

    create_receipts
    create_indexes
    create_references
    execute source
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Preserve immutable native notification delivery history'
  end

  private

  def create_receipts
    create_table TABLE do |table|
      table.bigint :account_id, :execution_id, null: false
      table.string :state, null: false, default: 'pending', limit: 20
      table.integer :attempt_count, :lock_version, null: false, default: 0
      # Historical identities, not foreign grants. Removing an assignee or a
      # dismissible inbox row must not erase the durable delivery receipt.
      table.bigint :recipient_account_user_id, :recipient_user_id, :notification_id
      table.string :result_code, limit: 50
      table.datetime :last_attempted_at, :delivered_at
      table.timestamps null: false
    end
  end

  def create_indexes
    add_index TABLE, %i[account_id execution_id], unique: true, name: 'cc_ending_notification_once'
    add_index TABLE, %i[account_id state id], name: 'cc_ending_notification_pending'
  end

  def create_references
    add_foreign_key TABLE, :jrc_contact_center_ending_scope_accounts,
                    column: :account_id, primary_key: :account_id, on_delete: :cascade
    add_foreign_key TABLE, :jrc_contact_center_ending_destination_executions,
                    column: %i[execution_id account_id], primary_key: %i[id account_id],
                    deferrable: :deferred, name: 'cc_ending_notification_execution_fk'
  end
end
