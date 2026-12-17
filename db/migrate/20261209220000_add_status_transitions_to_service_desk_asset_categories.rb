# frozen_string_literal: true

class AddStatusTransitionsToServiceDeskAssetCategories < ActiveRecord::Migration[7.1]
  def change
    add_column :jrc_service_desk_asset_categories, :status_transitions, :jsonb, null: false, default: {}
  end
end
