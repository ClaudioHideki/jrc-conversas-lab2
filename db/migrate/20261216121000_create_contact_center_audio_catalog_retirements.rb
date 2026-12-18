# frozen_string_literal: true

require 'digest'

# The historical asset/version receipt requires exact columns: keep that domain unchanged.
# This empty append-only catalogue decision preserves every existing file and reference.
class CreateContactCenterAudioCatalogRetirements < ActiveRecord::Migration[7.1]
  TABLE = :jrc_contact_center_audio_catalog_retirements
  COLUMNS = %w[id account_id unit_id audio_asset_id created_by_id created_at].freeze
  FUNCTIONS = %w[cc_audio_catalog_retirement_guard cc_audio_catalog_version_guard].freeze
  SQL_SOURCE = 'db/functions/20261216121000_contact_center_audio_catalog_retirements.sql'
  SQL_SHA256 = 'ce45dc2a363b974a7791c5aa25798bae030cdcb1b6141c35e655fab7e6ee6c0d'

  def up
    valid_source = Digest::SHA256.file(Rails.root.join(SQL_SOURCE)).hexdigest == SQL_SHA256
    raise ActiveRecord::MigrationError, 'Audio catalogue SQL source changed' unless valid_source

    require Rails.root.join('lib/jrc_contact_center/audio_file_schema_receipt')
    JrcContactCenter::AudioFileSchemaReceipt.new(connection).verify!
    return verify! if table_exists?(TABLE)

    create_receipts
    references
    execute File.binread(Rails.root.join(SQL_SOURCE))
    change_table_comment TABLE, fingerprint
    verify!
    JrcContactCenter::AudioFileSchemaReceipt.new(connection).verify!
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Preserve catalogue retirement decisions, audio versions and existing references'
  end

  private

  def create_receipts
    create_table TABLE do |t|
      t.bigint :account_id, :unit_id, :audio_asset_id, :created_by_id, null: false
      t.datetime :created_at, null: false
    end
    add_index TABLE, :audio_asset_id, unique: true, name: 'cc_audio_catalog_retirement_once'
    add_index TABLE, %i[account_id unit_id id], name: 'cc_audio_catalog_retirement_scope'
  end

  def references
    add_foreign_key TABLE, :accounts
    add_foreign_key TABLE, :users, column: :created_by_id, name: 'cc_audio_catalog_retirement_actor_fk'
    add_foreign_key TABLE, :jrc_contact_center_audio_assets, column: %i[account_id unit_id audio_asset_id],
                                                             primary_key: %i[account_id unit_id id], name: 'cc_audio_catalog_retirement_asset_fk'
  end

  def verify!
    valid = connection.columns(TABLE).map(&:name).sort == COLUMNS.sort && functions.length == 2 && triggers.length == 2
    valid &&= connection.table_comment(TABLE) == fingerprint
    raise ActiveRecord::MigrationError, 'Unexpected audio catalogue retirement schema; preserve data' unless valid
  end

  def fingerprint
    columns = connection.columns(TABLE).map { |row| [row.name, row.sql_type, row.null, row.default, row.default_function] }
    indexes = connection.indexes(TABLE).map { |row| [row.name, row.columns, row.unique, row.where] }.sort
    constraints = connection.select_rows(<<~SQL.squish)
      SELECT conname, pg_get_constraintdef(oid, true) FROM pg_constraint
      WHERE conrelid = '#{TABLE}'::regclass ORDER BY conname
    SQL
    "jrc_cc_audio_catalog_retirement_v1:#{Digest::SHA256.hexdigest(JSON.generate([columns, indexes, constraints, functions, triggers]))}"
  end

  def functions
    names = FUNCTIONS.map { |name| connection.quote(name) }.join(',')
    connection.select_rows(<<~SQL.squish)
      SELECT proname, pg_get_functiondef(oid) FROM pg_proc
      WHERE proname IN (#{names}) AND pronamespace = (SELECT relnamespace FROM pg_class WHERE oid = '#{TABLE}'::regclass)
      ORDER BY proname
    SQL
  end

  def triggers
    names = FUNCTIONS.map { |name| connection.quote(name) }.join(',')
    connection.select_rows(<<~SQL.squish)
      SELECT tgrelid::regclass::text, tgname, pg_get_triggerdef(oid, true) FROM pg_trigger
      WHERE NOT tgisinternal AND tgname IN (#{names})
        AND tgrelid IN ('#{TABLE}'::regclass, 'jrc_contact_center_audio_versions'::regclass)
      ORDER BY tgrelid::regclass::text, tgname
    SQL
  end
end
