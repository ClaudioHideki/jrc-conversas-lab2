# frozen_string_literal: true

class AddJrcModuleLimitsToAccountUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :account_users, :jrc_module_limits, :jsonb, default: {}, null: false
  end
end
