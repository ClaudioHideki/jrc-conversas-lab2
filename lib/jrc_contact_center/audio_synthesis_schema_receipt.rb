# frozen_string_literal: true

require 'json'
require 'digest'
require Rails.root.join('lib/jrc_contact_center/audio_file_schema_receipt')

# An additive receipt; the original audio SQL sources and column sets remain unchanged.
class JrcContactCenter::AudioSynthesisSchemaReceipt
  TABLES = %w[jrc_contact_center_audio_synthesis_requests jrc_contact_center_audio_synthesis_versions].freeze
  FUNCTIONS = %w[cc_audio_synthesis_request_guard cc_audio_synthesis_version_guard cc_audio_synthesis_origin_required].freeze

  def initialize(connection)
    @connection = connection
  end

  def stamp!
    TABLES.each { |table| @connection.change_table_comment(table, token) }
  end

  def verify!
    JrcContactCenter::AudioFileSchemaReceipt.new(@connection).verify!
    valid = TABLES.all? { |table| @connection.table_exists?(table) && @connection.table_comment(table) == token }
    valid &&= functions.length == 3 && triggers.length == 3
    raise ActiveRecord::MigrationError, 'Unexpected institutional synthesis schema; preserve receipts' unless valid
  end

  private

  def token
    structure = TABLES.map do |table|
      columns = @connection.columns(table).map { |row| [row.name, row.sql_type, row.null, row.default, row.default_function] }
      indexes = @connection.indexes(table).map { |row| [row.name, row.columns, row.unique, row.where] }.sort
      [table, columns, indexes]
    end
    "jrc_cc_audio_synthesis_v1:#{Digest::SHA256.hexdigest(JSON.generate([structure, constraints, functions, triggers]))}"
  end

  def constraints
    names = TABLES.map { |name| "#{@connection.quote(name)}::regclass" }.join(',')
    @connection.select_rows(<<~SQL.squish)
      SELECT conrelid::regclass::text, conname, pg_get_constraintdef(oid, true)
      FROM pg_constraint WHERE conrelid IN (#{names}) ORDER BY conrelid::regclass::text, conname
    SQL
  end

  def functions
    names = FUNCTIONS.map { |name| @connection.quote(name) }.join(',')
    @connection.select_rows(<<~SQL.squish)
      SELECT proname, pg_get_functiondef(oid) FROM pg_proc WHERE proname IN (#{names})
        AND pronamespace = 'public'::regnamespace ORDER BY proname
    SQL
  end

  def triggers
    names = FUNCTIONS.map { |name| @connection.quote(name) }.join(',')
    @connection.select_rows(<<~SQL.squish)
      SELECT tgrelid::regclass::text, tgname, pg_get_triggerdef(oid, true) FROM pg_trigger
      WHERE NOT tgisinternal AND tgname IN (#{names})
        AND tgrelid IN ('jrc_contact_center_audio_synthesis_requests'::regclass,
                       'jrc_contact_center_audio_synthesis_versions'::regclass,
                       'jrc_contact_center_audio_versions'::regclass)
      ORDER BY tgrelid::regclass::text, tgname
    SQL
  end
end
