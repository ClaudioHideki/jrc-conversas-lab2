# frozen_string_literal: true

class AddServiceDeskUnitsToBemteviIntegrations < ActiveRecord::Migration[7.1]
  def change
    change_column_null :jrc_bemtevi_integrations, :business_unit_id, true
    add_column :jrc_bemtevi_integrations, :service_desk_unit_id, :bigint
    add_index :jrc_bemtevi_integrations, %i[account_id service_desk_unit_id], unique: true, name: 'idx_jrc_bemtevi_integrations_on_sd_unit'
    add_foreign_key :jrc_bemtevi_integrations, :jrc_service_desk_units,
                    column: %i[account_id service_desk_unit_id], primary_key: %i[account_id id], on_delete: :restrict
    add_check_constraint :jrc_bemtevi_integrations, '(business_unit_id IS NULL) <> (service_desk_unit_id IS NULL)',
                         name: 'jrc_bemtevi_integrations_one_unit'
  end
end
