# Runs on a disposable test database in Actions only.
raise unless Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['POSTGRES_HOST'] == '127.0.0.1'
require 'webmock'
WebMock.enable!
WebMock.disable_net_connect!(allow_localhost: true)
raise unless ActiveRecord::Base.connection.current_database == 'brd_audit_test'
require Rails.root.join('db/migrate/20261228151000_add_brd_report_keys_to_telephony_call_records')
account = FactoryBot.create(:account, name: 'Central de Teste', locale: 'pt_BR')
record = TelephonyCallRecord.create!(account: account, provider: 'pabx_v1', external_tenant: '41', external_unique_id: 'example',
                                      extension: '1100', synced_at: Time.current)
original = record.attributes.except('report_did', 'report_queue')
change = AddBrdReportKeysToTelephonyCallRecords.new
2.times do
  change.migrate(:down)
  TelephonyCallRecord.reset_column_information
  raise unless TelephonyCallRecord.find(record.id).attributes == original
  change.migrate(:up)
  TelephonyCallRecord.reset_column_information
  raise unless TelephonyCallRecord.find(record.id).attributes == original.merge('report_did' => nil, 'report_queue' => nil)
end
puts 'BRD_MIGRATION_OK'
actor = FactoryBot.create(:user, :contact_center_eligible, account: account, role: :administrator, email: 'operacao@example.test',
                          name: 'Operação Sintética', display_name: 'Operação', password: ENV.fetch('LAB_PASSWORD'))
account.enable_features!('jrc_contact_center', 'custom_roles')
role = FactoryBot.create(:custom_role, account: account, permissions: %w[jrc_contact_center_view jrc_contact_center_administer jrc_contact_center_publish jrc_contact_center_configure jrc_contact_center_reports jrc_contact_center_supervise])
account.account_users.find_by!(user: actor).update!(custom_role: role)
unit = JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Central de Teste', code: 'LAB')
config = { 'enabled' => true, 'expected_tenant' => '41', 'technical_identity' => 'tenant_prefix', 'base_url' => 'https://fixture.example.test' }
integration = FactoryBot.create(:telephony_integration, account: account, pabx_settings: config, pabx_username: 'fixture', pabx_password: SecureRandom.hex)
FactoryBot.create(:sip_credential, user: actor, account: account, extension: '411100', call_history_extension: '1100',
                  history_authorized_at: Time.current, enabled: true, wss_server: 'wss://fixture.example.test', sip_domain: 'fixture.example.test',
                  username: '411100', password: SecureRandom.hex)
TelephonyCallRecord.create!(account: account, provider: 'pabx_v1', external_tenant: '41', external_unique_id: 'call-lab',
                            extension: '1100', started_at: Time.current, synced_at: Time.current, status: 'answered',
                            caller: '5550100', callee: '1100', direction: 'inbound', report_did: '5550100', report_queue: '7',
                            duration_seconds: 60, answered_seconds: 42, has_recording: false)
File.write(File.join(ENV.fetch('RUNNER_TEMP'), 'account'), account.id.to_s)
rule = { issuer_company_id: nil, business_unit_id: nil, resources: %w[extensions numbers ivr audio hours queues], trunks: [4,7], queues: [7] }
scope = { account_id: account.id, integration_id: integration.id, accountcode: '41', url: config['base_url'], units: { unit.id.to_s => rule } }
File.write(File.join(ENV.fetch('RUNNER_TEMP'), 'fixture-scope'), scope.to_json)
origin = Digest::SHA256.hexdigest([account.id, integration.id, config['base_url'], '41', '41'].to_json)
JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SAC', name: 'Atendimento', external_ref: 'brd:queue:7')
seed = lambda do |resource,id,name,extra|
  JrcContactCenter::PabxEntry.create!(account: account, resource: resource, unit: unit, origin: origin, external_id: id.to_s,
    scope_snapshot: JrcContactCenter::ConfigurationAuditSnapshot.capture(unit).fetch('scope'),
    content: { id: id.to_s, name: name }.merge(extra).to_json)
end
40.times { |i| seed.call('extensions',i+1,(1100+i).to_s,{trunk: i < 25 ? '4' : '7',label:"Ramal #{1100+i}"}) }
seed.call('audio',2,'Boas-vindas',{kind:'aud'})
seed.call('ivr',3,'Menu principal',{audio_id:'2',timeout:'5',repeat:'2',ddr:'0',options:[
  {key:'1',redirect:'Q',id:'7',type:'QUEUE'},{key:'2',redirect:'R',id:'3',type:'SIP'},{key:'9',redirect:'F'}]})
seed.call('numbers',1,'•••• 0101',{route_code:'U',route_ref:'3'})
puts 'BRD_SEED_OK'
