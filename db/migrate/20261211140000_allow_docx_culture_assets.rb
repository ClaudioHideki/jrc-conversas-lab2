# frozen_string_literal: true

class AllowDocxCultureAssets < ActiveRecord::Migration[7.1]
  def up
    replace_kind_constraint("kind IN ('pdf', 'pptx', 'docx')")
  end

  def down
    replace_kind_constraint("kind IN ('pdf', 'pptx')")
  end

  private

  def replace_kind_constraint(expression)
    remove_check_constraint :jrc_culture_assets, name: :culture_asset_kind
    add_check_constraint :jrc_culture_assets, expression, name: :culture_asset_kind
  end
end
