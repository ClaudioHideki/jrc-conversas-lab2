# frozen_string_literal: true

require 'json'
require 'digest'

# Read-only verification of the migrated and exported/reloaded local association.
# No member enrollment, permission grant, provider command or link is created.
module JrcContactCenter::SyntheticTeamQueueSchemaProbe
  TABLE = 'jrc_contact_center_team_queue_links'
  VERSION = '20261130150000'
  DATABASES = { 'fresh' => 'jrc_sd_bc_portal_concurrency_20261025_test',
                'reload' => 'jrc_cc_access_schema_reload_synthetic' }.freeze

  def self.record(stage)
    guard!(stage)
    connection = ApplicationRecord.connection
    structure = schema(connection)
    verify!(connection, structure)
    count = JrcContactCenter::TeamQueueLink.count
    raise 'Team queue installation must not create associations' unless count.zero?

    proof = { stage: stage, product_sha: ENV.fetch('GITHUB_SHA'), migration_version: VERSION,
              table_count: count, verified: true, structure: structure,
              structure_sha256: Digest::SHA256.hexdigest(JSON.generate(structure)) }
    File.write("/tmp/call-center-team-queue-schema-#{stage}.json", JSON.pretty_generate(proof))
  end

  def self.schema(connection)
    columns = connection.columns(TABLE).sort_by(&:name).map { |column| column_shape(column) }
    keys = connection.foreign_keys(TABLE).sort_by(&:to_table).map { |key| key_shape(key) }
    indexes = connection.indexes(TABLE).sort_by(&:name).map { |index| index_shape(index) }
    { primary_key: connection.primary_key(TABLE), columns: columns, foreign_keys: keys, indexes: indexes }
  end

  def self.column_shape(column)
    { name: column.name, type: column.type.to_s, limit: column.limit, nullable: column.null,
      default: column.default, default_function: column.default_function }
  end

  def self.key_shape(key)
    { table: key.to_table, columns: Array(key.column), primary_key: Array(key.primary_key),
      on_delete: key.on_delete&.to_s, on_update: key.options[:on_update]&.to_s,
      validated: key.options.fetch(:validate, true), deferrable: [nil, false].exclude?(key.options[:deferrable]) }
  end

  def self.index_shape(index)
    { name: index.name, columns: index.columns, unique: index.unique, where: index.where }
  end

  def self.verify!(connection, structure)
    valid = structure.fetch(:primary_key) == 'id' && valid_columns?(structure.fetch(:columns))
    valid &&= structure.fetch(:foreign_keys) == expected_keys
    valid &&= valid_indexes?(structure.fetch(:indexes))
    valid &&= connection.select_value("SELECT COUNT(*) FROM schema_migrations WHERE version = '#{VERSION}'").to_i == 1
    raise 'Unexpected native team queue schema or migration identity' unless valid
  end

  def self.valid_columns?(columns)
    return false unless columns.pluck(:name) == %w[account_id created_at id queue_id team_id updated_at]

    columns.all? do |column|
      expected = column.fetch(:name).end_with?('_at') ? ['datetime', nil] : ['integer', 8]
      expected == [column.fetch(:type), column.fetch(:limit)] && !column.fetch(:nullable) && valid_default?(column)
    end
  end

  def self.valid_default?(column)
    column.fetch(:name) == 'id' || (column.fetch(:default).nil? && column.fetch(:default_function).nil?)
  end

  def self.expected_keys
    rows = [['accounts', ['account_id'], ['id'], 'cascade'],
            ['jrc_contact_center_queues', %w[account_id queue_id], %w[account_id id], nil],
            ['teams', %w[team_id account_id], %w[id account_id], 'cascade']]
    rows.map do |table, columns, primary_key, on_delete|
      { table: table, columns: columns, primary_key: primary_key, on_delete: on_delete,
        on_update: nil, validated: true, deferrable: false }
    end
  end

  def self.valid_indexes?(indexes)
    ordinary = indexes.reject { |index| index.fetch(:unique) }
    unique = indexes.select { |index| index.fetch(:unique) }
    ordinary.map { |index| index.fetch(:columns) }.sort == [%w[account_id], %w[queue_id], %w[team_id]] &&
      ordinary.all? { |index| index.fetch(:where).nil? } &&
      unique == [{ name: 'cc_team_queue_link_identity', columns: %w[team_id queue_id], unique: true, where: nil }]
  end

  def self.guard!(stage)
    config = ApplicationRecord.connection_db_config
    owned = runner_owned? && config.configuration_hash[:host] == '127.0.0.1' &&
            config.database == DATABASES.fetch(stage) && ApplicationRecord.connection.current_database == config.database &&
            !ApplicationRecord.connection.transaction_open?
    raise 'Exclusive disposable team queue schema diagnostics required' unless owned
  end

  def self.runner_owned?
    Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
      ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15'
  end
end
