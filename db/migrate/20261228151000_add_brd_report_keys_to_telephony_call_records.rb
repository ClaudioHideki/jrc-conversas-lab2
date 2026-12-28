# frozen_string_literal: true

class AddBrdReportKeysToTelephonyCallRecords < ActiveRecord::Migration[7.1]
  def change
    change_table :telephony_call_records, bulk: true do |table|
      table.string :report_did
      table.string :report_queue
    end
  end
end
