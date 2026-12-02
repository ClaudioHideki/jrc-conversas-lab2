# frozen_string_literal: true

require 'json'
require 'digest'

# Evidence only. Never installs/repairs a table or changes grants or policies.
module JrcContactCenter::SyntheticEndingNotificationSchemaProbe
  TABLE = 'jrc_contact_center_ending_notification_deliveries'
  DATABASES = {
    'fresh' => 'jrc_sd_bc_portal_concurrency_20261025_test',
    'reload' => 'jrc_cc_access_schema_reload_synthetic',
    'populated' => 'jrc_cc_ending_notification_upgrade_synthetic'
  }.freeze

  def self.record(stage)
    guard!(stage)
    connection = ApplicationRecord.connection
    components = structure(connection)
    count = connection.select_value("SELECT count(*) FROM #{TABLE}").to_i
    raise 'Installation cannot invent historical notification work' unless count.zero?
    raise 'Exactly two native notification references required' unless connection.foreign_keys(TABLE).size == 2
    raise 'Immutable native notification trigger required' unless components.fetch(:triggers).size == 1

    proof = { stage: stage, source_sha: ENV.fetch('GITHUB_SHA'), synthetic: true, receipt_count: count,
              components: components, component_hashes: components.transform_values { |value| Digest::SHA256.hexdigest(JSON.generate(value)) } }
    File.write("/tmp/call-center-ending-notification-schema-#{stage}.json", JSON.pretty_generate(proof))
    proof
  end

  def self.guard!(stage)
    config = ApplicationRecord.connection_db_config
    owned = owned_runner? && config.configuration_hash[:host] == '127.0.0.1' &&
            config.database == DATABASES.fetch(stage) && ApplicationRecord.connection.current_database == config.database
    raise 'Exclusive notification schema diagnostics required' unless owned && !ApplicationRecord.connection.transaction_open?
  end

  def self.owned_runner?
    Rails.env.test? && ENV.fetch('GITHUB_ACTIONS', nil) == 'true' && ENV.fetch('RUNNER_ENVIRONMENT', nil) == 'github-hosted' &&
      ENV.fetch('REDIS_URL', nil) == 'redis://127.0.0.1:6379/15'
  end

  def self.structure(connection)
    {
      columns: connection.columns(TABLE).map { |column| [column.name, column.sql_type, column.null, column.default] },
      constraints: connection.select_rows(<<~SQL.squish),
        SELECT conname, pg_get_constraintdef(oid) FROM pg_constraint
        WHERE conrelid = '#{TABLE}'::regclass ORDER BY conname
      SQL
      indexes: connection.select_rows("SELECT indexname, indexdef FROM pg_indexes WHERE tablename = '#{TABLE}' ORDER BY indexname"),
      triggers: connection.select_rows(<<~SQL.squish),
        SELECT tgname, tgenabled, pg_get_triggerdef(oid) FROM pg_trigger
        WHERE tgrelid = '#{TABLE}'::regclass AND NOT tgisinternal ORDER BY tgname
      SQL
      function: connection.select_value("SELECT pg_get_functiondef('cc_ending_notification_delivery_guard()'::regprocedure)")
    }
  end
end
