# frozen_string_literal: true

class AllowMp4CultureAssets < ActiveRecord::Migration[7.1]
  def up
    remove_check_constraint :jrc_culture_assets, name: :culture_asset_kind
    add_check_constraint :jrc_culture_assets, "kind IN ('pdf', 'pptx', 'docx', 'xlsx', 'mp4')", name: :culture_asset_kind
  end

  def down
    if select_value("SELECT 1 FROM jrc_culture_assets WHERE kind = 'mp4' LIMIT 1")
      raise ActiveRecord::IrreversibleMigration, 'MP4 publications are present'
    end

    remove_check_constraint :jrc_culture_assets, name: :culture_asset_kind
    add_check_constraint :jrc_culture_assets, "kind IN ('pdf', 'pptx', 'docx', 'xlsx')", name: :culture_asset_kind
  end
end
