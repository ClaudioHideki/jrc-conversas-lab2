# frozen_string_literal: true

require 'digest'

# Prospective empty technical receipts. Never activates a provider or generates audio.
class CreateContactCenterAudioSynthesis < ActiveRecord::Migration[7.1]
  REQUESTS = :jrc_contact_center_audio_synthesis_requests
  ORIGINS = :jrc_contact_center_audio_synthesis_versions
  SQL = 'db/functions/20261211190000_contact_center_audio_synthesis.sql'
  RECEIPT = 'lib/jrc_contact_center/audio_synthesis_schema_receipt.rb'
  SOURCE_HASHES = {
    SQL => 'c4e8063f8e08e594ec6a5efca2952602dc7310f1516bb6b206283a964c1e9b59',
    RECEIPT => 'fd10d91b5dcad3f7fd7769da9a17242114577e0893a45ed40a9f22f5cdf12333'
  }.freeze

  def up
    verify_sources!
    require Rails.root.join(RECEIPT)
    receipt = JrcContactCenter::AudioSynthesisSchemaReceipt.new(connection)
    return receipt.verify! if [REQUESTS, ORIGINS].any? { |table| table_exists?(table) }

    install_schema
    receipt.stamp!
    receipt.verify!
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Preserve synthesis input, uncertain outcomes and immutable native provenance'
  end

  private

  def verify_sources!
    SOURCE_HASHES.each do |path, expected|
      raise ActiveRecord::MigrationError, 'Synthesis schema source identity mismatch' unless
        Digest::SHA256.file(Rails.root.join(path)).hexdigest == expected
    end
  end

  def install_schema
    JrcContactCenter::AudioFileSchemaReceipt.new(connection).verify!
    create_requests
    create_origins
    references
    constraints
    execute File.binread(Rails.root.join(SQL))
    JrcContactCenter::AudioFileSchemaReceipt.new(connection).stamp!
  end

  def create_requests
    create_table REQUESTS do |t|
      t.bigint :account_id, :unit_id, :actor_user_id, :actor_account_user_id, :provider_id, null: false
      t.string :idempotency_key, null: false, limit: 100
      t.string :input_digest, :configuration_fingerprint, null: false, limit: 64
      t.jsonb :input_parameters, :configuration, :scope_snapshot, null: false
      t.string :state, null: false, default: 'processing', limit: 20
      t.bigint :blob_id, :byte_size, :saved_version_id
      t.string :output_sha256, limit: 64
      t.jsonb :provenance, :observation, null: false, default: {}
      t.string :result_code, limit: 80
      t.integer :lock_version, null: false, default: 0
      t.timestamps null: false
    end
    add_index REQUESTS, %i[account_id unit_id id], unique: true, name: 'cc_synthesis_request_origin'
    add_index REQUESTS, %i[account_id unit_id actor_user_id idempotency_key], unique: true, name: 'cc_synthesis_request_once'
    add_index REQUESTS, :blob_id, unique: true, name: 'cc_synthesis_request_blob'
    add_index REQUESTS, :saved_version_id, unique: true, name: 'cc_synthesis_saved_version'
  end

  def create_origins
    create_table ORIGINS do |t|
      t.bigint :account_id, :unit_id, :audio_synthesis_request_id, :audio_version_id, null: false
      t.bigint :copied_from_version_id
      t.datetime :created_at, null: false
    end
    add_index ORIGINS, :audio_version_id, unique: true, name: 'cc_synthesis_version_once'
    add_index ORIGINS, :audio_synthesis_request_id, name: 'cc_synthesis_version_request'
  end

  def references
    add_foreign_key REQUESTS, :accounts
    add_foreign_key REQUESTS, :jrc_contact_center_units,
                    column: %i[account_id unit_id], primary_key: %i[account_id id], name: 'cc_synthesis_unit_fk'
    add_foreign_key REQUESTS, :active_storage_blobs, column: :blob_id, name: 'cc_synthesis_blob_fk'
    add_foreign_key REQUESTS, :jrc_contact_center_audio_versions, column: %i[account_id unit_id saved_version_id],
                                                                  primary_key: %i[account_id unit_id id], name: 'cc_synthesis_saved_fk'
    add_foreign_key ORIGINS, REQUESTS, column: %i[account_id unit_id audio_synthesis_request_id],
                                       primary_key: %i[account_id unit_id id], name: 'cc_synthesis_origin_request_fk'
    %i[audio_version_id copied_from_version_id].each do |key|
      add_foreign_key ORIGINS, :jrc_contact_center_audio_versions, column: [:account_id, :unit_id, key],
                                                                   primary_key: %i[account_id unit_id id], name: "cc_synthesis_#{key}_fk"
    end
  end

  def constraints
    # Explicit text literals survive pg_get_constraintdef -> schema reload without implicit varchar casts.
    add_check_constraint REQUESTS, "state::text IN ('processing'::text,'ready'::text,'saved'::text," \
                                   "'failed'::text,'uncertain'::text,'cancelled'::text)", name: 'cc_synthesis_state'
    add_check_constraint REQUESTS, "input_digest ~ '^[0-9a-f]{64}$' AND configuration_fingerprint ~ '^[0-9a-f]{64}$'",
                         name: 'cc_synthesis_input_sha'
    add_check_constraint REQUESTS, "idempotency_key ~ '^[A-Za-z0-9_-]{16,100}$' AND lock_version >= 0", name: 'cc_synthesis_request_key'
    add_check_constraint REQUESTS, "jsonb_typeof(input_parameters) = 'object' AND jsonb_typeof(configuration) = 'object' AND " \
                                   "jsonb_typeof(scope_snapshot) = 'object' AND jsonb_typeof(provenance) = 'object' AND " \
                                   "jsonb_typeof(observation) = 'object'", name: 'cc_synthesis_objects'
    add_check_constraint REQUESTS, "COALESCE(scope_snapshot ->> 'account_id' = account_id::text AND " \
                                   "scope_snapshot ->> 'unit_id' = unit_id::text, false)",
                         name: 'cc_synthesis_corporate_origin'
    add_check_constraint REQUESTS, "(state <> 'ready' OR blob_id IS NOT NULL) AND (state = 'ready' OR blob_id IS NULL) AND " \
                                   "(state <> 'saved' OR saved_version_id IS NOT NULL) AND " \
                                   "(state = 'saved' OR saved_version_id IS NULL)", name: 'cc_synthesis_state_references'
    add_check_constraint REQUESTS, "(state::text NOT IN ('ready'::text,'saved'::text) OR " \
                                   "(byte_size > 0 AND output_sha256 ~ '^[0-9a-f]{64}$'))", name: 'cc_synthesis_output'
    version_type_constraint
  end

  def version_type_constraint
    remove_check_constraint :jrc_contact_center_audio_versions, name: 'cc_audio_version_type'
    add_check_constraint :jrc_contact_center_audio_versions,
                         "source_kind::text IN ('user_upload'::text,'browser_capture'::text,'nico_synthesis'::text) AND " \
                         "content_type::text IN ('audio/mpeg'::text,'audio/wav'::text,'audio/ogg'::text,'audio/mp4'::text,'audio/webm'::text)",
                         name: 'cc_audio_version_type'
  end
end
