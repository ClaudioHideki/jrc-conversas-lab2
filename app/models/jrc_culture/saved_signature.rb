# frozen_string_literal: true

class JrcCulture::SavedSignature < ApplicationRecord
  self.table_name = 'jrc_culture_saved_signatures'

  belongs_to :account_user
end
