# frozen_string_literal: true

require 'json'
require 'digest'

# Read-only fresh/reload receipt. The new capability changes neither the native
# subject boundaries nor any user's eligibility, grant, denial or team membership.
module JrcContactCenter::SyntheticRecordingShareSchemaProbe
  TABLE = 'jrc_contact_center_access_grants'
  VERSION = '20261130153000'
  CAPABILITIES = %w[
    jrc_contact_center_view jrc_contact_center_operate jrc_contact_center_supervise jrc_contact_center_configure
    jrc_contact_center_reports jrc_contact_center_administer jrc_contact_center_monitor jrc_contact_center_recordings_view
    jrc_contact_center_recordings_listen jrc_contact_center_recordings_download jrc_contact_center_publish
    jrc_contact_center_approve jrc_contact_center_audit jrc_contact_center_quality_review jrc_contact_center_recordings_share
  ].freeze
  DATABASES = { 'fresh' => 'jrc_sd_bc_portal_concurrency_20261025_test',
                'reload' => 'jrc_cc_access_schema_reload_synthetic' }.freeze

  def self.record(stage)
    guard!(stage)
    connection = ApplicationRecord.connection
    structure = schema(connection)
    verify!(connection, structure)
    count = JrcContactCenter::AccessGrant.count
    raise 'Recording share installation must not create grants' unless count.zero?

    proof = { stage: stage, product_sha: ENV.fetch('GITHUB_SHA'), migration_version: VERSION,
              table_count: count, verified: true, structure: structure,
              structure_sha256: Digest::SHA256.hexdigest(JSON.generate(structure)) }
    File.write("/tmp/call-center-recording-share-schema-#{stage}.json", JSON.pretty_generate(proof))
  end

  def self.schema(connection)
    checks = connection.check_constraints(TABLE).sort_by(&:name).map do |check|
      { name: check.name, expression: check.expression, validated: check.validate? }
    end
    keys = connection.foreign_keys(TABLE).sort_by(&:to_table).map { |key| key_shape(key) }
    { checks: checks, foreign_keys: keys, capabilities: CAPABILITIES }
  end

  def self.key_shape(key)
    { table: key.to_table, columns: Array(key.column), primary_key: Array(key.primary_key),
      on_delete: key.on_delete&.to_s, on_update: key.options[:on_update]&.to_s,
      validated: key.options.fetch(:validate, true), deferrable: [nil, false].exclude?(key.options[:deferrable]) }
  end

  def self.verify!(connection, structure)
    valid = structure.fetch(:checks) == expected_checks(connection) && structure.fetch(:foreign_keys) == expected_keys
    valid &&= JrcContactCenter::ModulePolicy::PERMISSIONS.sort == CAPABILITIES.sort
    valid &&= connection.select_value("SELECT COUNT(*) FROM schema_migrations WHERE version = '#{VERSION}'").to_i == 1
    raise 'Unexpected recording share capability schema or migration identity' unless valid
  end

  def self.expected_checks(connection)
    entries = CAPABILITIES.map { |capability| "#{connection.quote(capability)}::text" }.join(', ')
    checks = { 'cc_access_one_subject' => '(account_user_id IS NULL) <> (team_id IS NULL)',
               'cc_access_team_allow_only' => "team_id IS NULL OR NOT eligible AND denied = '{}'::text[]" }
    %w[allowed denied].each { |field| checks["cc_access_#{field}_known"] = "#{field} <@ ARRAY[#{entries}]" }
    checks.sort.map { |name, expression| { name: name, expression: expression, validated: true } }
  end

  def self.expected_keys
    rows = [['account_users', %w[account_user_id account_id], %w[id account_id]],
            ['accounts', ['account_id'], ['id']], ['teams', %w[team_id account_id], %w[id account_id]]]
    rows.map do |table, columns, primary_key|
      { table: table, columns: columns, primary_key: primary_key, on_delete: 'cascade', on_update: nil, validated: true, deferrable: false }
    end
  end

  def self.guard!(stage)
    config = ApplicationRecord.connection_db_config
    owned = runner_owned? && config.configuration_hash[:host] == '127.0.0.1' &&
            config.database == DATABASES.fetch(stage) && ApplicationRecord.connection.current_database == config.database &&
            !ApplicationRecord.connection.transaction_open?
    raise 'Exclusive disposable recording share schema diagnostics required' unless owned
  end

  def self.runner_owned?
    Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
      ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15'
  end
end
