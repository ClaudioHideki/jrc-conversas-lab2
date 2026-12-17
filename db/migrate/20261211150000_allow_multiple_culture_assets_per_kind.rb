# frozen_string_literal: true

class AllowMultipleCultureAssetsPerKind < ActiveRecord::Migration[7.1]
  def change
    remove_index :jrc_culture_assets, %i[version_id kind], unique: true
  end
end
