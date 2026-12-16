# frozen_string_literal: true

class AddDocumentDetailsToJrcCultureVersions < ActiveRecord::Migration[7.1]
  def up
    change_table :jrc_culture_versions, bulk: true do |t|
      t.string :document_code, limit: 50
      t.string :category, default: 'manual', null: false
      t.string :department, limit: 100
      t.date :review_on
      t.text :content
    end
    remove_check_constraint :jrc_culture_assets, name: :culture_asset_kind
    add_check_constraint :jrc_culture_assets, "kind IN ('pdf', 'pptx', 'docx', 'xlsx')", name: :culture_asset_kind
  end

  def down
    remove_check_constraint :jrc_culture_assets, name: :culture_asset_kind
    add_check_constraint :jrc_culture_assets, "kind IN ('pdf', 'pptx', 'docx')", name: :culture_asset_kind
    remove_columns :jrc_culture_versions, :document_code, :category, :department, :review_on, :content
  end
end
