# frozen_string_literal: true

class AddBackofficeSharedVisibility < ActiveRecord::Migration[7.1]
  def up
    add_column :account_users, :backoffice_shared_visibility, :boolean, default: false, null: false
    execute <<~SQL
      WITH enabled AS (
        UPDATE account_users
           SET backoffice_shared_visibility = TRUE, updated_at = CURRENT_TIMESTAMP
         WHERE account_id = 1 AND user_id IN (27, 30) AND role = 0
           AND EXISTS (SELECT 1 FROM accounts WHERE id = 1 AND lower(btrim(name)) = 'grupo jrc')
         RETURNING id, account_id
      )
      INSERT INTO audits (auditable_id, auditable_type, associated_id, associated_type, action, audited_changes, comment, created_at)
      SELECT id, 'AccountUser', account_id, 'Account', 'update',
             '{"backoffice_shared_visibility":[false,true]}'::jsonb, 'initial_backoffice_shared_visibility', CURRENT_TIMESTAMP
        FROM enabled
    SQL
  end

  def down
    remove_column :account_users, :backoffice_shared_visibility
  end
end
