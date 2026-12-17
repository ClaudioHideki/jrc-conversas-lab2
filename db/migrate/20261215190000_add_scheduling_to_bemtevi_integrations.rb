# frozen_string_literal: true

class AddSchedulingToBemteviIntegrations < ActiveRecord::Migration[7.1]
  def change
    add_column :jrc_bemtevi_integrations, :automatic_sync, :boolean, null: false, default: false
    add_column :jrc_bemtevi_integrations, :radius_agent_code, :integer
    add_column :jrc_bemtevi_integrations, :sync_error_source, :string
  end
end
