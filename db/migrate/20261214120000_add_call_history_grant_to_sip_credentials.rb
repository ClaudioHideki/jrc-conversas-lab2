class AddCallHistoryGrantToSipCredentials < ActiveRecord::Migration[7.1]
  def change
    add_column :sip_credentials, :history_authorized_at, :datetime, if_not_exists: true
    add_index :sip_credentials, "account_id, (COALESCE(NULLIF(call_history_extension, ''), extension))",
              unique: true, where: 'history_authorized_at IS NOT NULL', name: 'index_active_call_history_extension', if_not_exists: true
  end
end
