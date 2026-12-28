# frozen_string_literal: true

require 'csv'
require 'caxlsx'

# Export precisely the authorized page. No provider response, recording
# reference or extra user identity is accepted here.
class Pabx::HistoryExport
  COLUMNS = %i[started_at extension direction status total_duration_seconds talk_duration_seconds has_recording].freeze
  HEADINGS = ['Data', 'Ramal', 'Direção', 'Resultado', 'Total (s)', 'Conversação (s)', 'Com gravação'].freeze

  def initialize(calls)
    @rows = [HEADINGS] + calls.map { |row| row.values_at(*COLUMNS).map { |value| safe(value) } }
  end

  def csv
    CSV.generate(force_quotes: true) { |csv| @rows.each { |row| csv << row } }
  end

  def xlsx
    package = Axlsx::Package.new
    package.workbook.add_worksheet(name: 'CDR') do |sheet|
      @rows.each { |row| sheet.add_row(row, types: Array.new(COLUMNS.length, :string)) }
    end
    package.to_stream.read
  end

  private

  def safe(value)
    text = value.to_s
    text.lstrip.start_with?('=', '+', '-', '@') ? "'#{text}" : text
  end
end
