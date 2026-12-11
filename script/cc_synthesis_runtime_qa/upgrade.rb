# Frozen synthetic baseline/upgrade proof, not a production seed or migration.
require 'digest'
require 'json'
require Rails.root.join('script/jrc_call_center_audio_storage_guard')
JrcContactCenter::SyntheticAudioStorageGuard.call
storage_name = 'cc_synthesis_upgrade_owned'
storage_root = File.join(ENV.fetch('RUNNER_TEMP'), 'synthesis-upgrade-owned-storage')
ActiveStorage::Blob.services = ActiveStorage::Service::Registry.new(
  storage_name => { service: 'Disk', root: storage_root }
)
ActiveStorage::Blob.service = ActiveStorage::Blob.services.fetch(storage_name)
raise 'Named owned storage required' unless ActiveStorage::Blob.service.name.to_s == storage_name
JrcContactCenter::SyntheticAudioStorageGuard.call
path = '/tmp/cc-synthesis-upgrade-state.json'
if ENV.fetch('SYNTHESIS_UPGRADE_STAGE') == 'baseline'
  require 'factory_bot_rails'
  FactoryBot.find_definitions unless FactoryBot.factories.registered?(:account)
  require Rails.root.join('script/jrc_call_center_legacy_audio_receipt')
  account = FactoryBot.create(:account)
  actor = FactoryBot.create(:user, :contact_center_eligible, account: account)
  account.enable_features!('jrc_contact_center', 'audit_logs', 'custom_roles')
  member = account.account_users.find_by!(user: actor)
  role = FactoryBot.create(:custom_role, account: account, permissions: %w[jrc_contact_center_view jrc_contact_center_configure])
  member.update!(custom_role: role)
  company = account.master_companies.create!(name: 'SYNTHETIC upgrade issuer', relationship_type: 'internal')
  business = account.jrc_crm_business_units.create!(operating_company: company, code: 'SYNTH-UPGRADE', name: 'SYNTHETIC upgrade unit')
  unit = JrcContactCenter::Unit.create!(account: account, code: 'SYNTH-UPGRADE', name: business.name, kind: 'sac',
                                      settings: { issuer_company_id: company.id, business_unit_id: business.id })
  account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: company,
                                             business_unit_id: business.id, active: true, structure_managed: true)
  bytes = "RIFF#{[52].pack('V')}WAVEfmt #{[16, 1, 1, 8_000, 16_000, 2, 16].pack('VvvVVvv')}data#{[16].pack('V')}#{"\0" * 16}".b
  require 'tempfile'
  Tempfile.create(['synthetic-upgrade', '.wav']) do |file|
    file.binmode
    file.write(bytes)
    file.flush
    file.rewind
    upload = ActionDispatch::Http::UploadedFile.new(tempfile: file, filename: 'SYNTHETIC.wav', type: 'audio/wav')
    access = JrcContactCenter::AudioLibraryAccess.new(context: { account: account, user: actor, account_user: member })
    version = JrcContactCenter::SyntheticLegacyAudioReceipt.new(access: access).create!(
      unit_id: unit.id, attributes: { name: 'SYNTHETIC pre-upgrade audio' }, file: upload, key: 'synthetic-pre-synthesis-upgrade'
    )
    File.write(path, JSON.generate(version_id: version.id, blob_id: version.blob_id, account_id: account.id,
                                   unit_id: unit.id, sha256: version.sha256, byte_size: version.byte_size))
  end
  raise 'New domain already present in immutable baseline' if ActiveRecord::Base.connection.table_exists?(:jrc_contact_center_audio_synthesis_requests)
else
  expected = JSON.parse(File.read(path))
  version = JrcContactCenter::AudioVersion.find(expected.fetch('version_id'))
  actual = version.attributes.slice('blob_id', 'account_id', 'unit_id', 'sha256', 'byte_size')
  raise 'Existing audio changed during upgrade' unless actual == expected.except('version_id')
  raise 'Existing source was relabeled' unless version.source_kind == 'user_upload'
  raise 'Existing storage identity changed' unless version.blob.service_name == storage_name
  version.blob.open { |file| raise 'Existing bytes changed' unless Digest::SHA256.file(file.path).hexdigest == expected.fetch('sha256') }
  raise 'Migration generated requests' unless JrcContactCenter::AudioSynthesisRequest.count.zero?
  require Rails.root.join('db/migrate/20261211190000_create_contact_center_audio_synthesis')
  2.times { CreateContactCenterAudioSynthesis.new.up }
  require Rails.root.join('script/jrc_call_center_synthesis_schema_probe')
  JrcContactCenter::SyntheticSynthesisSchemaProbe.record('populated')
  File.write('/tmp/cc-synthesis-upgrade-verified.json', JSON.generate(
    product_sha: ENV.fetch('GITHUB_SHA'), baseline_sha: 'd534b739e618b6fc99d874fbc1db3205aeeb5b51',
    populated_native_audio_preserved: true, bytes_preserved: true, idempotent_reruns: 2,
    external_provider_execution: false, real_customer_data: false
  ))
end
