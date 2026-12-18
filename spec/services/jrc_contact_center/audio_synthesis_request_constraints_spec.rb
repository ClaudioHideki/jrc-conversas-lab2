# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db/migrate/20261211190000_create_contact_center_audio_synthesis')

RSpec.describe JrcContactCenter::AudioSynthesisRequest do
  self.use_transactional_tests = false
  include_context 'with an institutional synthesis request'

  def sql_update(record, attributes)
    connection = ApplicationRecord.connection
    fields = attributes.map do |column, value|
      value = JSON.generate(value) if value.is_a?(Hash)
      "#{connection.quote_column_name(column)} = #{connection.quote(value)}"
    end
    connection.execute(
      "UPDATE #{connection.quote_table_name(record.class.table_name)} SET #{fields.join(', ')} WHERE id = #{connection.quote(record.id)}"
    )
  end

  it 'rejects even SQL mutation of the original synthesis input' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    expect do
      sql_update(record, input_parameters: parameters.merge('text' => 'SYNTHETIC changed'))
    end.to raise_error(ActiveRecord::StatementInvalid, /identity and input are immutable/)
    expect(record.reload.input_parameters).to eq(parameters)
  end

  it 'cannot reactivate an uncertain charged attempt even through SQL' do
    access = JrcContactCenter::AudioSynthesisAccess.new(context: context)
    record, = JrcContactCenter::AudioSynthesisReceipts.new(access: access).claim!(unit_id: unit.id, key: key, parameters: parameters)
    record.update!(state: 'uncertain', result_code: 'speech_outcome_unknown')
    expect do
      sql_update(record, state: 'processing')
    end.to raise_error(ActiveRecord::StatementInvalid, /cannot be automatically retried/)
    expect(record.reload.state).to eq('uncertain')
    expect(a_request(:post, speech_endpoint)).not_to have_been_made
  end

  it 'cannot move an existing receipt into another native unit through SQL' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    expect do
      sql_update(record, unit_id: units.last.id)
    end.to raise_error(ActiveRecord::StatementInvalid, /identity and input are immutable/)
    expect(record.reload.unit_id).to eq(unit.id)
  end

  it 'keeps received synthesis provenance immutable independently of mutable provider settings' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    original = record.provenance.deep_dup
    expect do
      sql_update(record, provenance: original.merge('requested_model' => 'SYNTHETIC fake model'))
    end.to raise_error(ActiveRecord::StatementInvalid, /Received synthesis identity is immutable/)
    expect(record.reload.provenance).to eq(original)
  end

  it 'protects ready draft bytes from native orphan compensation and generic blob purge' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    blob = record.blob
    expect { JrcContactCenter::PrivateAudioBlob.clean_uncommitted(blob) }.not_to raise_error
    expect { blob.purge }.not_to raise_error
    expect(ActiveStorage::Blob.exists?(blob.id)).to be(true)
    expect(blob.download).to eq(bytes)
  end

  it 'atomically links one immutable source to a native version and releases only its redundant draft blob' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    draft_blob_id = record.blob_id
    version = JrcContactCenter::AudioSynthesisSave.new(context: context).call(
      unit_id: unit.id, key: key, attributes: { name: 'SYNTHETIC immutable source' }
    )
    origin = JrcContactCenter::AudioSynthesisVersion.find_by!(audio_version: version)
    expect(origin.audio_synthesis_request_id).to eq(record.id)
    expect(record.reload.saved_version_id).to eq(version.id)
    expect(ActiveStorage::Blob.exists?(draft_blob_id)).to be(false)
    expect(version.blob.download).to eq(bytes)
    expect do
      JrcContactCenter::AudioSynthesisVersion.where(id: origin.id).delete_all
    end.to raise_error(ActiveRecord::StatementInvalid, /version origins are immutable/)
  end

  it 'preserves exact generation provenance through the existing native copy service' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    original = JrcContactCenter::AudioSynthesisSave.new(context: context).call(
      unit_id: unit.id, key: key, attributes: { name: 'SYNTHETIC generated source' }
    )
    expected = JrcContactCenter::AudioAssetRevision.token(original.audio_asset, version: original)
    duplicate = JrcContactCenter::AudioCopies.new(access: JrcContactCenter::AudioLibraryAccess.new(context: context)).call(
      asset_id: original.audio_asset_id, version_id: original.id, expected: expected,
      key: 'synthetic-generated-copy-0002', attributes: { name: 'SYNTHETIC generated copy' }
    )
    link = JrcContactCenter::AudioSynthesisVersion.find_by!(audio_version: duplicate)
    expect([link.audio_synthesis_request_id, link.copied_from_version_id]).to eq([record.id, original.id])
    expect(duplicate.source_kind).to eq('nico_synthesis')
    expect(duplicate.blob_id).not_to eq(original.blob_id)
    expect([original.blob.download, duplicate.blob.download]).to eq([bytes, bytes])
  end

  it 'verifies idempotent migration reexecution without changing receipts or stored source identities' do
    record = JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    original = record.attributes.deep_dup
    expect { CreateContactCenterAudioSynthesis.new.up }.not_to raise_error
    expect(record.reload.attributes).to eq(original)
    expect { JrcContactCenter::AudioFileSchemaReceipt.new(ApplicationRecord.connection).verify! }.not_to raise_error
    expect { JrcContactCenter::AudioSynthesisSchemaReceipt.new(ApplicationRecord.connection).verify! }.not_to raise_error
  end

  it 'preserves exact schema receipts when PostgreSQL reparses both synthesis state checks' do
    connection = ApplicationRecord.connection
    table = 'jrc_contact_center_audio_synthesis_requests'
    receipt = JrcContactCenter::AudioSynthesisSchemaReceipt.new(connection)
    expect { receipt.verify! }.not_to raise_error
    ApplicationRecord.transaction do
      %w[cc_synthesis_state cc_synthesis_output].each do |name|
        definition = connection.select_value(<<~SQL.squish)
          SELECT pg_get_constraintdef(oid, true) FROM pg_constraint
          WHERE conrelid = #{connection.quote(table)}::regclass AND conname = #{connection.quote(name)}
        SQL
        expect(definition).to start_with('CHECK (')
        connection.execute("ALTER TABLE #{connection.quote_table_name(table)} DROP CONSTRAINT #{connection.quote_column_name(name)}")
        connection.execute(
          "ALTER TABLE #{connection.quote_table_name(table)} ADD CONSTRAINT #{connection.quote_column_name(name)} #{definition}"
        )
        expect { receipt.verify! }.not_to raise_error
      end
      raise ActiveRecord::Rollback
    end
    expect { receipt.verify! }.not_to raise_error
  end

  it 'rejects a tampered constraint on reexecution instead of silently restamping an incomplete schema' do
    ApplicationRecord.transaction do
      ApplicationRecord.connection.execute('ALTER TABLE jrc_contact_center_audio_synthesis_requests DROP CONSTRAINT cc_synthesis_state')
      expect { CreateContactCenterAudioSynthesis.new.up }.to raise_error(ActiveRecord::MigrationError, /Unexpected institutional synthesis schema/)
      raise ActiveRecord::Rollback
    end
    expect { JrcContactCenter::AudioSynthesisSchemaReceipt.new(ApplicationRecord.connection).verify! }.not_to raise_error
  end

  it 'rejects even an otherwise native Nico-labelled version without its committed generation origin' do
    asset = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC unbound source')
    input = JrcContactCenter::AudioFileInput.new(file: upload)
    blob = JrcContactCenter::PrivateAudioBlob.upload(file: upload, filename: input.filename, content_type: input.content_type)
    expect do
      ApplicationRecord.transaction do
        JrcContactCenter::AudioVersion.create!(
          input.version_attributes.merge(account: account, unit_id: unit.id, audio_asset: asset, blob: blob, created_by: actor,
                                         number: 1, source_kind: 'nico_synthesis', idempotency_key: key, input_digest: '0' * 64)
        )
        ApplicationRecord.connection.execute('SET CONSTRAINTS cc_audio_synthesis_origin_required IMMEDIATE')
      end
    end.to raise_error(ActiveRecord::StatementInvalid, /Nico audio requires durable synthesis provenance/)
    expect(JrcContactCenter::AudioVersion.where(audio_asset: asset)).to be_empty
  ensure
    JrcContactCenter::PrivateAudioBlob.clean_uncommitted(blob)
  end
end
