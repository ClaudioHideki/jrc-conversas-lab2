# frozen_string_literal: true

require_relative 'jrc_call_center_typed_destination_upgrade'
require_relative 'jrc_call_center_ending_notification_schema_probe'

# Reuse the established legacy source/effect builders in a separate disposable
# database. This is populated v1 evidence, not a claim of populated typed rows.
class JrcContactCenter::SyntheticEndingNotificationUpgrade < JrcContactCenter::SyntheticTypedDestinationUpgrade
  DATABASE = 'jrc_cc_ending_notification_upgrade_synthetic'
  BEFORE = '/tmp/call-center-ending-notification-before.json'
  AFTER = '/tmp/call-center-ending-notification-upgrade.json'
  HISTORY = 'jrc_contact_center_ending_notification_deliveries'

  def prepare
    guard!(installed: false)
    create_identity
    @account.update!(name: 'SYNTHETIC ending notification upgrade')
    JrcServiceDesk::NativeExecutionContext.with(account: @account, account_user: @member, user: @member.user) do
      create_configuration
      activate_rule
      create_attendance
      create_existing_task
    end
    create_existing_success
    create_existing_attempt
    proof = { sha: ENV.fetch('GITHUB_SHA'), synthetic: true, account_id: @account.id,
              records: records.map { |row| snapshot(row) }, native_notifications: Notification.where(account: @account).count }
    File.write(BEFORE, JSON.pretty_generate(proof))
  end

  def verify
    guard!(installed: true)
    before = baseline!
    before.fetch('records').each { |row| verify_record!(row) }
    count = JrcContactCenter::EndingNotificationDelivery.where(account: @account).count
    raise 'Installation cannot backfill pending notices' unless count.zero?
    raise 'Installation cannot send inbox notices' unless Notification.where(account: @account).count == before.fetch('native_notifications')

    schema = JrcContactCenter::SyntheticEndingNotificationSchemaProbe.record('populated')
    proof = { source_sha: before.fetch('sha'), synthetic: true, preserved_records: before.fetch('records'),
              exact_old_columns_and_values_preserved: true, existing_native_tasks: 2, existing_v1_successes: 1,
              populated_typed_history: false, notification_receipts: count, schema: schema,
              automatic_grants_or_retroactive_work: false }
    File.write(AFTER, JSON.pretty_generate(proof))
    proof
  end

  private

  def guard!(installed:)
    config = ApplicationRecord.connection_db_config
    owned = runner_owned? && owned_database?(config) && !ApplicationRecord.connection.transaction_open?
    raise 'Exclusive committed notification upgrade database required' unless owned
    raise 'Unexpected notification installation stage' unless ApplicationRecord.connection.table_exists?(HISTORY) == installed

    tables = JrcContactCenter::SyntheticTypedDestinationUpgrade::TABLES
    raise 'Existing typed history schema required' unless tables.all? { |table| ApplicationRecord.connection.table_exists?(table) }

    ActiveJob::Base.queue_adapter = :test
    WebMock.enable!
    WebMock.disable_net_connect!(allow_localhost: true)
  end

  def owned_database?(config)
    config.configuration_hash[:host] == '127.0.0.1' && config.database == DATABASE && ApplicationRecord.connection.current_database == DATABASE
  end

  def baseline!
    before = JSON.parse(File.read(BEFORE))
    valid = before.fetch('sha') == ENV.fetch('GITHUB_SHA') && before.fetch('synthetic') == true
    raise 'Notification upgrade source identity mismatch' unless valid

    @account = Account.find(before.fetch('account_id'))
    raise 'Owned synthetic notification account required' unless @account.name == 'SYNTHETIC ending notification upgrade'

    before
  end
end
