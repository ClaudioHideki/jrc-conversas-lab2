# frozen_string_literal: true

class JrcBemtevi::Customer < ApplicationRecord
  self.table_name = 'jrc_bemtevi_customers'

  belongs_to :integration, class_name: 'JrcBemtevi::Integration'
  belongs_to :company, class_name: 'JrcCustomers::Company', optional: true
end
