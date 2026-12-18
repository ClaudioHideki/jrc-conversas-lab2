# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db/migrate/20261120120000_create_contact_center_audio_files')
require Rails.root.join('db/migrate/20261216121000_create_contact_center_audio_catalog_retirements')

RSpec.describe CreateContactCenterAudioCatalogRetirements do
  include_context 'with an institutional audio receipt'

  before do
    config = ActiveRecord::Base.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && config.database == 'jrc_sd_bc_portal_concurrency_20261025_test'
    raise 'Exclusively owned synthetic catalogue database required' unless owned
  end

  def in_owned_catalogue_upgrade
    connection = ActiveRecord::Base.connection
    connection.transaction(requires_new: true) do
      connection.execute('CREATE SCHEMA cc_audio_catalog_upgrade_synthetic')
      tables = %w[accounts users account_users jrc_contact_center_units jrc_contact_center_audio_folders
                  active_storage_blobs active_storage_attachments]
      tables.each { |name| connection.execute("CREATE TABLE cc_audio_catalog_upgrade_synthetic.#{name} (LIKE public.#{name} INCLUDING ALL)") }
      previous = connection.schema_search_path
      begin
        connection.schema_search_path = 'cc_audio_catalog_upgrade_synthetic'
        CreateContactCenterAudioFiles.new.up
        yield connection
      ensure
        connection.schema_search_path = previous
      end
      raise ActiveRecord::Rollback
    end
  end

  it 'adds an empty catalogue decision ledger without modifying a populated original audio identity or its old schema receipt' do
    asset = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC populated catalogue identity')
    in_owned_catalogue_upgrade do |connection|
      %w[accounts users account_users jrc_contact_center_units jrc_contact_center_audio_folders].each do |table|
        connection.execute("INSERT INTO #{table} SELECT * FROM public.#{table}")
      end
      connection.execute("INSERT INTO jrc_contact_center_audio_assets SELECT * FROM public.jrc_contact_center_audio_assets WHERE id = #{asset.id}")
      before = connection.select_one("SELECT * FROM jrc_contact_center_audio_assets WHERE id = #{asset.id}")
      old_stamp = connection.table_comment(:jrc_contact_center_audio_assets)
      described_class.new.up
      expect(connection.select_value('SELECT COUNT(*) FROM jrc_contact_center_audio_catalog_retirements').to_i).to eq(0)
      expect(connection.select_one("SELECT * FROM jrc_contact_center_audio_assets WHERE id = #{asset.id}")).to eq(before)
      expect(connection.table_comment(:jrc_contact_center_audio_assets)).to eq(old_stamp)
      expect { JrcContactCenter::AudioFileSchemaReceipt.new(connection).verify! }.not_to raise_error
      described_class.new.up
    end
    expect(asset.reload.name).to eq('SYNTHETIC populated catalogue identity')
  end

  it 'checks the actual current guard and schema definitions idempotently without creating a retirement' do
    count = JrcContactCenter::AudioCatalogRetirement.count
    described_class.new.up
    described_class.new.up
    expect(JrcContactCenter::AudioCatalogRetirement.count).to eq(count)
    index = ActiveRecord::Base.connection.indexes(:jrc_contact_center_audio_catalog_retirements)
                              .find { |row| row.name == 'cc_audio_catalog_retirement_once' }
    expect(index.unique).to be(true)
    expect(ActiveRecord::Base.connection.foreign_keys(:jrc_contact_center_audio_catalog_retirements).length).to eq(3)
    expect { JrcContactCenter::AudioFileSchemaReceipt.new(ActiveRecord::Base.connection).verify! }.not_to raise_error
  end

  it 'rejects unknown partial structures instead of stamping or repairing them' do
    in_owned_catalogue_upgrade do |connection|
      connection.create_table(:jrc_contact_center_audio_catalog_retirements) { |table| table.string :unreviewed }
      expect { described_class.new.up }.to raise_error(ActiveRecord::MigrationError, /Unexpected audio catalogue retirement schema/)
      expect(connection.columns(:jrc_contact_center_audio_catalog_retirements).map(&:name)).to eq(%w[id unreviewed])
    end
  end

  it 'detects a changed prospective guard while preserving the historical file receipt' do
    in_owned_catalogue_upgrade do |connection|
      described_class.new.up
      connection.execute('CREATE OR REPLACE FUNCTION cc_audio_catalog_version_guard() RETURNS trigger ' \
                         'LANGUAGE plpgsql AS $$ BEGIN RETURN NEW; END $$')
      expect { described_class.new.up }.to raise_error(ActiveRecord::MigrationError, /Unexpected audio catalogue retirement schema/)
      expect { JrcContactCenter::AudioFileSchemaReceipt.new(connection).verify! }.not_to raise_error
    end
  end

  it 'does not offer a destructive rollback of catalogue decisions or audio history' do
    expect { described_class.new.down }.to raise_error(ActiveRecord::IrreversibleMigration, /Preserve catalogue retirement/)
  end
end
