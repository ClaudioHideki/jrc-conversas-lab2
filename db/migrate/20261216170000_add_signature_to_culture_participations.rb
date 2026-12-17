# frozen_string_literal: true

class AddSignatureToCultureParticipations < ActiveRecord::Migration[7.1]
  def change
    change_table :jrc_culture_participations, bulk: true do |t|
      t.string :signature_method
      t.string :signer_name
      t.jsonb :signature_strokes
    end
  end
end
