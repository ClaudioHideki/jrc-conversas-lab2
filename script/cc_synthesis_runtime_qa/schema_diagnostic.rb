# Native catalog metadata only. A diagnostic never stamps or accepts a schema.
require 'digest'
require 'json'
require Rails.root.join('script/jrc_call_center_audio_storage_guard')
require Rails.root.join('lib/jrc_contact_center/audio_synthesis_schema_receipt')
JrcContactCenter::SyntheticAudioStorageGuard.call
stage = ENV.fetch('SYNTHESIS_SCHEMA_STAGE')
raise 'Explicit owned schema diagnostic required' unless %w[fresh reload populated].include?(stage)

connection = ApplicationRecord.connection
receipt = JrcContactCenter::AudioSynthesisSchemaReceipt.new(connection)
tables = JrcContactCenter::AudioSynthesisSchemaReceipt::TABLES
structure = tables.map do |table|
  columns = connection.columns(table).map { |row| [row.name, row.sql_type, row.null, row.default, row.default_function] }
  indexes = connection.indexes(table).map { |row| [row.name, row.columns, row.unique, row.where] }.sort
  [table, columns, indexes]
end
components = { structure: structure, constraints: receipt.send(:constraints),
               functions: receipt.send(:functions), triggers: receipt.send(:triggers) }
report = {
  diagnostic_only: true, whole_product_accepted: false, stage: stage, product_sha: ENV.fetch('GITHUB_SHA'),
  database: connection.pool.db_config.database, calculated_token: receipt.send(:token),
  stored_tokens: tables.index_with { |table| connection.table_comment(table) },
  components: components, component_sha256: components.transform_values { |value| Digest::SHA256.hexdigest(JSON.generate(value)) }
}
File.write("/tmp/cc-synthesis-schema-diagnostic-#{stage}.json", JSON.pretty_generate(report))
puts JSON.generate(stage: stage, diagnostic_only: true, component_sha256: report.fetch(:component_sha256))
