prefix = "jrc-bo-candidate-#{ENV.fetch('GITHUB_RUN_ID')}-1"
raise unless Rails.env.production? && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' && ENV['GITHUB_ACTIONS']=='true'
raise unless ENV['POSTGRES_HOST'] == "#{prefix}-pg" && ENV['REDIS_URL']=="redis://#{prefix}-redis:6379/15"
raise unless ActiveRecord::Base.connection.current_database=='backoffice_candidate_smoke_test'
raise unless File.read('/app/.git_sha').strip==ENV.fetch('CANDIDATE_SHA')
raise if ENV['SUPABASE_URL'].present? || ENV['OPENAI_API_KEY'].present? || ENV['DATABASE_URL'].present?
require Rails.root.join('db/migrate/20261228151000_add_brd_report_keys_to_telephony_call_records')
account = Account.find_by!(name: 'Isolated candidate smoke')
account.update!(locale: 'pt_BR', custom_attributes: account.custom_attributes.merge('nico_enabled' => true))
raise unless account.id==1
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
raise if ActiveRecord::MigrationContext.new(Rails.root.join('db/migrate')).needs_migration?
puts 'BRD_MIGRATION_OK'
actor = User.new(name: 'Operação Sintética', display_name: 'Operação', email: 'operacao@example.test',
  password: ENV.fetch('LAB_PASSWORD'), confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
actor.skip_confirmation_notification!
actor.save!
member = AccountUser.create!(user: actor, account: account, role: :administrator)
JrcContactCenter::AccessGrant.create!(account: account, account_user: member, eligible: true)
JrcCrm::UserBusinessUnit.create!(account: account, user: actor, scope: 'GROUP', active: true, structure_managed: true)
account.enable_features!(*%w[jrc_contact_center custom_roles jrc_crm jrc_campaigns jrc_projects jrc_service_desk jrc_broker jrc_flows jrc_customer_master jrc_relationship jrc_approvals crm reports agent_management team_management])
role = CustomRole.create!(name: 'Coordenação sintética', account: account, permissions: %w[jrc_contact_center_view jrc_contact_center_administer jrc_contact_center_publish jrc_contact_center_configure jrc_contact_center_reports jrc_contact_center_supervise jrc_contact_center_operate])
account.account_users.find_by!(user: actor).update!(custom_role: role)
unit = JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Central de Teste', code: 'LAB')
config = { 'enabled' => true, 'expected_tenant' => '41', 'technical_identity' => 'tenant_prefix', 'base_url' => 'https://fixture.example.test' }
integration = TelephonyIntegration.create!(provider: 'hodupbx', history_enabled: true, cdr_base_url: 'https://fixture.example.test', cdr_api_version: 'v1.4', cdr_token: SecureRandom.hex, tenant_type: 'TENANT', default_period_days: 7, account: account, pabx_settings: config, pabx_username: 'fixture', pabx_password: SecureRandom.hex)
SipCredential.create!( user: actor, account: account, extension: '411100', call_history_extension: '1100',
                  history_authorized_at: Time.current, enabled: true, wss_server: 'wss://fixture.example.test', sip_domain: 'fixture.example.test',
                  username: '411100', password: SecureRandom.hex)
TelephonyCallRecord.create!(account: account, provider: 'pabx_v1', external_tenant: '41', external_unique_id: 'call-lab',
                            extension: '1100', started_at: Time.current, synced_at: Time.current, status: 'answered',
                            caller: '5550100', callee: '1100', direction: 'inbound', report_did: '5550100', report_queue: '7',
                            duration_seconds: 60, answered_seconds: 42, has_recording: false)
File.write(File.join(ENV.fetch('RUNNER_TEMP'), 'account'), account.id.to_s)
operator_user = SuperAdmin.new(name: 'Operadora de Teste', display_name: 'Operadora', email: 'laboperator@example.test',
  password: ENV.fetch('LAB_PASSWORD'), confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
operator_user.skip_confirmation_notification!
operator_user.save!
op_link = AccountUser.create!(user: operator_user, account: account, role: :administrator)
JrcContactCenter::AccessGrant.create!(account: account, account_user: op_link, eligible: true)
JrcCrm::UserBusinessUnit.create!(account: account, user: operator_user, scope: 'GROUP', active: true, structure_managed: true)
op_link.update!(custom_role: role)
delegate = User.new(name: 'Delegação Sintética', display_name: 'Delegação', email: 'delegada@example.test',
  password: ENV.fetch('LAB_PASSWORD'), confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
delegate.skip_confirmation_notification!
delegate.save!
raise 'Unexpected synthetic delegate identity' unless delegate.id == 4 && delegate.reload.instance_of?(User) && !delegate.is_a?(SuperAdmin)
delegated_link = AccountUser.create!(user: delegate, account: account, role: :administrator)
JrcContactCenter::AccessGrant.create!(account: account, account_user: delegated_link, eligible: true)
JrcCrm::UserBusinessUnit.create!(account: account, user: delegate, scope: 'GROUP', active: true, structure_managed: true)
delegated_link.update!(custom_role: role)
puts 'DELEGATE_FIXTURE_OK User #4 administrator, no SuperAdmin'

rule = { issuer_company_id: nil, business_unit_id: nil, resources: %w[extensions numbers ivr audio hours queues operations],
         operators: [actor.id,operator_user.id,delegate.id], operator_ids: [actor.id,operator_user.id,delegate.id],
         operator_delegations: { delegate.id.to_s => %w[A054 A055] }, read_operations: %w[C013 A054 A112],write_operations: %w[C084 A055], targets: { 'C084'=>[3], 'A054'=>[41] }, trunks: [4,7], queues: [7] }
scope = { account_id: account.id, integration_id: integration.id, accountcode: '41', url: config['base_url'], units: { unit.id.to_s => rule } }
File.write(File.join(ENV.fetch('RUNNER_TEMP'), 'fixture-scope'), scope.to_json)
origin = Digest::SHA256.hexdigest([account.id, integration.id, config['base_url'], '41', '41'].to_json)
JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SAC', name: 'Atendimento', external_ref: 'brd:queue:7')
JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'LAB-LOCAL', service_kind: 'voice', name: 'Suporte sintético', status: 'active')
seed = lambda do |resource,id,name,extra|
  JrcContactCenter::PabxEntry.create!(account: account, resource: resource, unit: unit, origin: origin, external_id: id.to_s,
    scope_snapshot: JrcContactCenter::ConfigurationAuditSnapshot.capture(unit).fetch('scope'),
    content: { id: id.to_s, name: name }.merge(extra).to_json)
end
40.times { |i| seed.call('extensions',i+1,(1100+i).to_s,{label:"Ramal #{1100+i}",trunk: i < 25 ? '4' : '7'}) }
seed.call('audio',2,'Boas-vindas',{kind:'aud'})
seed.call('ivr',3,'Menu principal',{audio_id:'2',timeout:'5',repeat:'2',ddr:'0',options:[
  {key:'1',redirect:'Q',id:'7',type:'QUEUE'},{key:'2',redirect:'R',id:'3',type:'SIP'},{key:'9',redirect:'F'}]})
seed.call('numbers',1,'•••• 0101',{route_code:'U',route_ref:'3'})
admin = User.new(name: 'Administrador Sintético', email: 'admin@example.test',
  password: ENV.fetch('LAB_PASSWORD'), confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
admin.skip_confirmation_notification!
admin.save!
admin_link=AccountUser.create!(user: admin, account: account, role: :administrator)
JrcContactCenter::AccessGrant.create!(account: account, account_user: admin_link, eligible: true)
company=JrcServiceDesk::OperatorCompany.create!(account: account, code: 'LAB', name: 'Operadora Sintética', active: true)
JrcServiceDesk::Unit.create!(account: account, operator_company: company, code: 'QA', name: 'Unidade de Teste', active: true)
raise unless JrcBroker::Configuration.enabled? && account.reload.feature_enabled?('jrc_broker')
JrcCrm::UserBusinessUnit.create!(account: account, user: admin, scope: 'GROUP', active: true, structure_managed: true)
raise unless account.telephony_integration.reload.pabx_password.present? && JrcContactCenter::PabxEntry.where(account: account,resource: 'extensions').count==40
raise unless SipCredential.find_by!(user: actor, account: account).extension=='411100'
puts 'BRD_SEED_OK'

# Independent contract exercise against the installed classes. No external transport.
catalog = Pabx::BrdCatalog.new(Pabx::ScopeMapping.new(integration))
transport = Object.new
marker = 'fixture-redaction-' + SecureRandom.hex
keys = %w[secret md5secret remotesecret password pass_web two_factor_secret two_factor_recovery_codes remember_token]
rows = Array.new(53) { |i| { 'id'=>i+1,'accountcode'=>41,'name'=>"41#{1100+i}",'alias'=>"Ramal #{i}",'alias_name'=>"Equipe #{i}" }.merge(keys.index_with { marker }) }
total = 40
transport.define_singleton_method(:request) do |method, path|
  raise unless method == :get
  page = ['/api/v1/admin/ramais','/api/v1/admin/ramais?page=2'].index(path)+1
  { 'ramais'=>{'current_page'=>page,'last_page'=>(total / 50.0).ceil,'per_page'=>50,'total'=>total,'data'=>rows.take(total).slice((page-1)*50,50)},
    'status'=>{'411100'=>{'secret'=>marker}},'config'=>{'secret'=>marker},'ramais_status'=>{} }
end
[40,53].each do |n|
  total=n
  items,fields=catalog.validated_pairs(transport,'extensions')
  raise unless items.pluck(:id)==(1..n).map(&:to_s) && items.pluck(:name)==(1100...1100+n).map(&:to_s)
  projected=(1..(n/50.0).ceil).flat_map { |page| catalog.fetch(transport,'extensions',page: page).fetch(:rows) }
  raise if projected.length!=n || [items,fields,projected].to_json.include?(marker)
end
[['accountcode',42,'TENANT_MISMATCH'],['accountcode',nil,'TENANT_MISMATCH'],['id',1,'INVALID_RESPONSE']].each do |key,value,code|
  original = rows.last.fetch(key)
  value.nil? ? rows.last.delete(key) : rows.last[key]=value
  begin
    catalog.fetch(transport,'extensions')
    raise 'Invalid catalog accepted'
  rescue Pabx::Error => error
    raise unless error.code==code
  ensure
    rows.last[key]=original
  end
end
legacy=Object.new
legacy.define_singleton_method(:request) { |*| { 'status'=>'success','ramais'=>[{'id'=>3,'alias'=>'100'}] } }
raise unless catalog.fetch(legacy,'extensions')==[{id:'3',name:'100'}]
puts 'BRD_CATALOG_OK 40 53 scope redaction duplicate legacy'

fourth, pending = %w[quarto pendente].map do |name|
  u = User.new(name: "Teste #{name}", display_name: name.capitalize, email: "#{name}@example.test",
    password: ENV.fetch('LAB_PASSWORD'), confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
  u.skip_confirmation_notification!
  u.save!
  m = AccountUser.create!(user: u, account: account, role: :administrator)
  JrcContactCenter::AccessGrant.create!(account: account, account_user: m, eligible: true)
  JrcCrm::UserBusinessUnit.create!(account: account, user: u, scope: 'GROUP', active: true, structure_managed: true)
  m.update!(custom_role: role)
  u
end
ids = [actor.id,operator_user.id,delegate.id,fourth.id]
raise unless ids.uniq.length == 4 && !ids.include?(pending.id)
personal = rule.merge(operators: ids, operator_ids: ids, operator_identities: ids.map(&:to_s).zip([171,172,173,174]).to_h,
  operator_delegations: ids.map(&:to_s).index_with { ['A054'] }, read_operations: ['A054'], write_operations: [], targets: {'A054'=>[41]})
File.write(File.join(ENV.fetch('RUNNER_TEMP'), 'individual-scope'), scope.merge(units: {unit.id.to_s=>personal}).to_json)
