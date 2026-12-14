# frozen_string_literal: true

require 'digest'
require 'json'

# Exact prospective extension only. Unknown or partial schemas are refused.
# Legacy typed history retains its own verifier, updated only by the migration.
class JrcContactCenter::EndingNicoSchemaReceipt
  INVOCATIONS = 'jrc_contact_center_ending_nico_invocations'
  RECEIPTS = 'jrc_contact_center_ending_nico_receipts'
  TABLES = [INVOCATIONS, RECEIPTS].freeze
  COLUMNS = {
    INVOCATIONS => %w[id account_id attempt_id recording_id call_session_id external_call_id integration_sha256
                      source_evidence created_at integrity_sha256],
    RECEIPTS => %w[id account_id invocation_id analysis_id registered_call_id analysis_sha256 observed_audio_sha256
                   source_evidence created_at integrity_sha256]
  }.freeze
  FUNCTIONS = %w[cc_ending_nico_source cc_ending_nico_invocation_guard cc_ending_nico_receipt_guard
                 cc_ending_notification_delivery_guard].freeze
  TRIGGERS = [['cc_ending_nico_invocation_immutable', INVOCATIONS], ['cc_ending_nico_receipt_immutable', RECEIPTS]].freeze

  def initialize(connection)
    @connection = connection
  end

  def stamp!
    verify_structure!
    value = token
    TABLES.each { |table| @connection.change_table_comment(table, value) }
  end

  def verify!
    verify_structure!
    value = token
    return if TABLES.all? { |table| @connection.table_comment(table) == value }

    raise ActiveRecord::MigrationError, 'Unexpected ending Nico receipt schema; preserve evidence'
  end

  private

  def verify_structure!
    valid = expected_columns? && expected_references? && expected_definitions?
    raise ActiveRecord::MigrationError, 'Incomplete or unknown ending Nico schema' unless valid

    JrcContactCenter::EndingDestinationSchemaReceipt.new(@connection).verify!
  end

  def expected_columns?
    COLUMNS.all? do |table, expected|
      @connection.table_exists?(table) && @connection.columns(table).map(&:name).sort == expected.sort
    end
  end

  def expected_references?
    keys = TABLES.flat_map { |table| @connection.foreign_keys(table) }
    keys.length == 4 && keys.count { |key| key.deferrable == :deferred } == 2
  end

  def expected_definitions?
    functions.map(&:first).sort == FUNCTIONS.sort && triggers.map { |row| row.first(2) } == TRIGGERS
  end

  def structure
    TABLES.map do |table|
      columns = @connection.columns(table).map { |row| [row.name, row.sql_type, row.null, row.default, row.default_function, row.collation] }
      indexes = @connection.indexes(table).map { |row| [row.name, row.columns, row.unique, row.where] }.sort
      [table, columns, indexes]
    end
  end

  def table_oids
    TABLES.map { |table| "'#{table}'::regclass" }.join(', ')
  end

  def constraints
    @connection.select_rows(<<~SQL.squish)
      SELECT c.relname, k.conname, pg_get_constraintdef(k.oid, true)
      FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid
      WHERE k.conrelid IN (#{table_oids}) ORDER BY c.relname, k.conname
    SQL
  end

  def functions
    names = FUNCTIONS.map { |name| "'#{name}'" }.join(', ')
    @connection.select_rows(<<~SQL.squish)
      SELECT proname, pg_get_functiondef(oid) FROM pg_proc WHERE proname IN (#{names})
      AND pronamespace = (SELECT relnamespace FROM pg_class WHERE oid = '#{INVOCATIONS}'::regclass) ORDER BY proname
    SQL
  end

  def triggers
    @connection.select_rows(<<~SQL.squish)
      SELECT t.tgname, c.relname, pg_get_triggerdef(t.oid, true), t.tgenabled FROM pg_trigger t
      JOIN pg_class c ON c.oid = t.tgrelid WHERE NOT t.tgisinternal AND t.tgrelid IN (#{table_oids}) ORDER BY t.tgname
    SQL
  end

  def token
    legacy = JrcContactCenter::EndingDestinationSchemaReceipt::TABLES.map { |table| @connection.table_comment(table) }
    "jrc_cc_ending_nico_v1:#{Digest::SHA256.hexdigest(JSON.generate([structure, constraints, functions, triggers, legacy]))}"
  end
end
