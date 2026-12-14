# frozen_string_literal: true

require 'digest'

# Empty prospective technical receipts. No grants, backfill, activations or IO.
# Published migration/SQL files remain byte-identical.
class CreateContactCenterEndingNicoReceipts < ActiveRecord::Migration[7.1]
  INVOCATIONS = :jrc_contact_center_ending_nico_invocations
  RECEIPTS = :jrc_contact_center_ending_nico_receipts
  SQL = 'db/functions/20261214190000_contact_center_ending_nico_receipts.sql'
  RECEIPT = 'lib/jrc_contact_center/ending_nico_schema_receipt.rb'
  LEGACY = 'lib/jrc_contact_center/ending_destination_schema_receipt.rb'
  NOTIFICATIONS = 'db/functions/20261202010000_contact_center_ending_notification_deliveries.sql'
  SOURCES = {
    SQL => 'a01ad3840f661bf7307f92d7c1450f5fe34f70d46216fc9565fcf2e884239331',
    RECEIPT => '4786f1103922175052a56b8aba355c277e7e3f5a31dc14edb766bb7d11f5ad08',
    LEGACY => 'c9a18646d496cc2ec06605dfaaa81290ad5ea030419dc10fe170d00015899f7b',
    NOTIFICATIONS => 'd7bebdda1c79d16808e3479342e265e4616df585e6a76d126f8e0c8ef10939bd'
  }.freeze

  def up
    load_sources!
    receipt = JrcContactCenter::EndingNicoSchemaReceipt.new(connection)
    return receipt.verify! if [INVOCATIONS, RECEIPTS].any? { |table| table_exists?(table) }

    legacy = JrcContactCenter::EndingDestinationSchemaReceipt.new(connection)
    legacy.verify! # Unknown old schema must never be normalized or restamped.
    verify_notification_predecessor!
    create_tables
    create_indexes
    create_references
    create_constraints
    extend_typed_constraints
    execute File.read(Rails.root.join(SQL))
    legacy.stamp!
    legacy.verify!
    receipt.stamp!
    receipt.verify!
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Ending Nico history requires a separately reviewed rollback'
  end

  private

  def load_sources!
    SOURCES.each do |path, expected|
      raise ActiveRecord::MigrationError, 'Unreviewed ending Nico source' unless Digest::SHA256.file(Rails.root.join(path)).hexdigest == expected
    end
    require Rails.root.join(LEGACY.delete_suffix('.rb'))
    require Rails.root.join(RECEIPT.delete_suffix('.rb'))
  end

  def verify_notification_predecessor!
    original = File.read(Rails.root.join(NOTIFICATIONS))
    expected = original[/CREATE FUNCTION cc_ending_notification_delivery_guard\(\).*? AS \$\$(.*?)\$\$;/m, 1]
    actual = connection.select_value(<<~SQL.squish)
      SELECT prosrc FROM pg_proc WHERE oid = 'cc_ending_notification_delivery_guard()'::regprocedure
    SQL
    raise ActiveRecord::MigrationError, 'Unknown predecessor notification guard; preserve schema' unless expected && actual == expected
  end

  def create_tables
    create_table INVOCATIONS do |table|
      table.bigint :account_id, :attempt_id, :recording_id, :call_session_id, null: false
      table.string :external_call_id, null: false, limit: 255
      table.string :integration_sha256, :integrity_sha256, null: false, limit: 64
      table.jsonb :source_evidence, null: false
      table.datetime :created_at, null: false
    end
    create_table RECEIPTS do |table|
      table.bigint :account_id, :invocation_id, null: false
      table.string :analysis_id, :registered_call_id, null: false, limit: 255
      table.string :analysis_sha256, :integrity_sha256, null: false, limit: 64
      table.string :observed_audio_sha256, limit: 64
      table.jsonb :source_evidence, null: false
      table.datetime :created_at, null: false
    end
  end

  def create_indexes
    add_index INVOCATIONS, %i[id account_id], unique: true, name: 'cc_nico_invocation_account'
    add_index INVOCATIONS, %i[account_id attempt_id], unique: true, name: 'cc_nico_one_invocation'
    add_index INVOCATIONS, %i[account_id external_call_id id], name: 'cc_nico_call_admissions'
    add_index RECEIPTS, %i[id account_id], unique: true, name: 'cc_nico_receipt_account'
    add_index RECEIPTS, %i[account_id invocation_id], unique: true, name: 'cc_nico_one_receipt'
  end

  def create_references
    [INVOCATIONS, RECEIPTS].each do |table|
      add_foreign_key table, :jrc_contact_center_ending_scope_accounts,
                      column: :account_id, primary_key: :account_id, on_delete: :cascade
    end
    add_foreign_key INVOCATIONS, :jrc_contact_center_ending_destination_attempts,
                    column: %i[attempt_id account_id], primary_key: %i[id account_id], deferrable: :deferred, name: 'cc_nico_invocation_attempt_fk'
    add_foreign_key RECEIPTS, INVOCATIONS,
                    column: %i[invocation_id account_id], primary_key: %i[id account_id], deferrable: :deferred, name: 'cc_nico_receipt_invocation_fk'
    # Recording IDs are immutable historical references. A live FK would block
    # the native metadata retention lifecycle; insertion checks the actual row.
  end

  def create_constraints
    add_check_constraint INVOCATIONS, 'account_id > 0 AND attempt_id > 0 AND recording_id > 0 AND call_session_id > 0',
                         name: 'cc_nico_invocation_identity'
    add_check_constraint INVOCATIONS, "external_call_id ~ '^[0-9A-Za-z_.:-]{1,255}$'", name: 'cc_nico_invocation_call'
    add_check_constraint INVOCATIONS, "integration_sha256 ~ '^[0-9a-f]{64}$' AND integrity_sha256 ~ '^[0-9a-f]{64}$'",
                         name: 'cc_nico_invocation_digests'
    add_check_constraint RECEIPTS, 'account_id > 0 AND invocation_id > 0', name: 'cc_nico_receipt_identity'
    add_check_constraint RECEIPTS, "analysis_id ~ '^[0-9A-Za-z_.:-]{1,255}$' AND registered_call_id ~ '^[0-9A-Za-z_.:-]{1,255}$'",
                         name: 'cc_nico_receipt_analysis'
    add_check_constraint RECEIPTS, "analysis_sha256 ~ '^[0-9a-f]{64}$' AND integrity_sha256 ~ '^[0-9a-f]{64}$' AND " \
                                   "(observed_audio_sha256 IS NULL OR observed_audio_sha256 ~ '^[0-9a-f]{64}$')",
                         name: 'cc_nico_receipt_digests'
    [INVOCATIONS, RECEIPTS].each do |table|
      add_check_constraint table, "jsonb_typeof(source_evidence) = 'object' AND octet_length(source_evidence::text) <= 8192",
                           name: table == INVOCATIONS ? 'cc_nico_invocation_source' : 'cc_nico_receipt_source'
    end
  end

  def extend_typed_constraints
    {
      jrc_contact_center_ending_destination_consents: 'consent',
      jrc_contact_center_ending_destination_attempts: 'attempt',
      jrc_contact_center_ending_destination_executions: 'execution'
    }.each do |table, name|
      remove_check_constraint table, name: "cc_typed_#{name}_operation"
      allowed = <<~SQL.squish
        (destination_kind = 'project_task' AND operation = 'create_task') OR
        (destination_kind = 'crm' AND operation::text = ANY (ARRAY['create_lead'::text,'create_activity'::text])) OR
        (destination_kind = 'service_desk' AND operation::text = ANY (ARRAY['create_ticket'::text,'update_ticket'::text])) OR
        (destination_kind = 'nico' AND operation = 'analyze_recording')
      SQL
      add_check_constraint table, allowed, name: "cc_typed_#{name}_operation"
    end
    execution_type_constraint
  end

  def execution_type_constraint
    table = :jrc_contact_center_ending_destination_executions
    remove_check_constraint table, name: 'cc_typed_execution_type'
    allowed = <<~SQL.squish
      (operation = 'create_task' AND target_type = 'JrcProjects::Task') OR
      (operation = 'create_lead' AND target_type = 'JrcCrm::Lead') OR
      (operation = 'create_activity' AND target_type = 'JrcCrm::Activity') OR
      (operation::text = ANY (ARRAY['create_ticket'::text,'update_ticket'::text]) AND target_type = 'JrcServiceDesk::Ticket') OR
      (operation = 'analyze_recording' AND target_type = 'JrcContactCenter::EndingNicoReceipt')
    SQL
    add_check_constraint table, allowed, name: 'cc_typed_execution_type'
  end
end
