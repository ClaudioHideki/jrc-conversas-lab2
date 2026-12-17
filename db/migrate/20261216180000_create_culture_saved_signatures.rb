# frozen_string_literal: true

class CreateCultureSavedSignatures < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_culture_saved_signatures do |t|
      t.references :account_user, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.jsonb :strokes, null: false
      t.timestamps
    end
  end
end
