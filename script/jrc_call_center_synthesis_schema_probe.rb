# frozen_string_literal: true

require 'json'
require 'digest'
require Rails.root.join('script/jrc_call_center_audio_storage_guard')
require Rails.root.join('lib/jrc_contact_center/audio_synthesis_schema_receipt')

# Schema metadata only; never text, credentials, audio bytes or customer rows.
module JrcContactCenter::SyntheticSynthesisSchemaProbe
  def self.record(stage)
    JrcContactCenter::SyntheticAudioStorageGuard.call
    raise 'Owned synthesis schema stage required' unless %w[fresh reload populated].include?(stage)

    connection = ApplicationRecord.connection
    receipt = JrcContactCenter::AudioSynthesisSchemaReceipt.new(connection)
    receipt.verify!
    token = receipt.send(:token)
    comments = JrcContactCenter::AudioSynthesisSchemaReceipt::TABLES.index_with { |table| connection.table_comment(table) }
    result = {
      stage: stage, source_sha: ENV.fetch('GITHUB_SHA'), database: connection.pool.db_config.database,
      schema_token: token, stored_tokens: comments, schema_verified: true,
      sql_source_SHA256: Digest::SHA256.file(Rails.root.join('db/functions/20261211190000_contact_center_audio_synthesis.sql')).hexdigest
    }
    File.write("/tmp/call-center-synthesis-schema-#{stage}.json", JSON.pretty_generate(result))
  end
end
