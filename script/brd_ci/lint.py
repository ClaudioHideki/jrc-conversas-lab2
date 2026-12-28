from pathlib import Path
import json,subprocess
import hashlib
def normalized(kind,data):
 issues={}
 for row in (data['files'] if kind=='rb' else data):
  name=Path(row.get('path') or row.get('filePath')).name
  messages=row.get('offenses') if kind=='rb' else row['messages']
  assert name not in issues
  issues[name]=sorted([(o.get('line') or o['location']['line'],o.get('cop_name') or o['ruleId'],o['severity']) for o in messages])
 print('LINT',kind,len(issues),sum(map(len,issues.values())))
 return hashlib.sha256(json.dumps(issues,sort_keys=True).encode()).hexdigest()

checks={'rb': [['app/controllers/api/v1/accounts/call_history_controller.rb', 'app/controllers/api/v1/accounts/jrc_contact_center/pabx_monitor_controller.rb', 'app/models/telephony_call_record.rb', 'app/models/telephony_integration.rb', 'app/services/jrc_contact_center/pabx_catalog_sync.rb', 'app/services/pabx/access.rb', 'app/services/pabx/brd_catalog.rb', 'app/services/pabx/brd_details.rb', 'app/services/pabx/brd_extension_pages.rb', 'app/services/pabx/brd_inventory.rb', 'app/services/pabx/brd_live.rb', 'app/services/pabx/brd_live_roster.rb', 'app/services/pabx/brd_menu_guard.rb', 'app/services/pabx/brd_pages.rb', 'app/services/pabx/brd_publication_probe.rb', 'app/services/pabx/brd_queue_guard.rb', 'app/services/pabx/brd_resource_pages.rb', 'app/services/pabx/client.rb', 'app/services/pabx/contract.rb', 'app/services/pabx/history_export.rb', 'app/services/pabx/monitor_snapshot.rb', 'app/services/pabx/provider.rb', 'app/services/pabx/scope_mapping.rb', 'app/services/pabx/settings.rb', 'app/services/pabx/sync.rb', 'db/migrate/20261228151000_add_brd_report_keys_to_telephony_call_records.rb', 'spec/requests/api/v1/accounts/jrc_contact_center/pabx_catalog_sync_spec.rb', 'spec/requests/api/v1/accounts/pabx_history_spec.rb', 'spec/services/pabx/brd_catalog_spec.rb', 'spec/services/pabx/brd_live_spec.rb', 'spec/services/pabx/brd_menu_guard_spec.rb', 'spec/services/pabx/brd_publication_probe_spec.rb', 'spec/services/pabx/brd_resource_pages_spec.rb', 'spec/services/pabx/client_spec.rb', 'spec/services/pabx/contract_brd_history_spec.rb', 'spec/services/pabx/provider_spec.rb'], '1b18b8b4e622f4f7aa3f6d54194bcfc569eab23316e2a44c8f0d06abd13f0350'], 'js': [['app/javascript/dashboard/api/callHistory.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdMenuMap.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdSimulation.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdSimulation.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdTools.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdTrunks.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDesk.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ExtensionDialog.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxPublicationFields.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxResourceSync.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/BrdMonitor.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxMonitorPage.vue', 'app/javascript/dashboard/routes/dashboard/webphone/CallHistoryPanel.vue', 'app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.spec.js', 'app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.vue'], '7ffb5ec4f92d937152bfa526c9b671a685933f8a4c91b3fcfc38724ace2d85f6']}
for kind,(files,digest) in checks.items():
 cmd=['bundle','exec','rubocop','--no-parallel','--cache','false','--format','json'] if kind=='rb' else ['node_modules/.bin/eslint','--format','json']
 result=subprocess.run(cmd+files,capture_output=True)
 assert result.returncode in (0,1),result.stderr[:280]
 raw=result.stdout[result.stdout.index(b'{"metadata"' if kind=='rb' else b'[{'):]
 data=json.loads(raw)
 if normalized(kind,data)!=digest:
  for row in data['files'] if kind=='rb' else data:
   print(Path(row.get('path') or row.get('filePath')).name,len(row['offenses'] if kind=='rb' else row['messages']))
  raise RuntimeError('Expected different lint findings')
 print('LINT_MATCH',kind,digest)

file='spec/requests/api/v1/accounts/jrc_contact_center/audio_bytes_spec.rb'
old=subprocess.check_output(['git','show','a2f3c8f0e06c86b81a89891054da92a5b1766263:'+file])
new=Path(file).read_bytes()
assert new.replace(b'response.body.b).not_to include(bytes)', b'response.body).not_to include(bytes)') == old and old != new
def audio_report(code):
 r=subprocess.run(['bundle','exec','rubocop','--no-parallel','--cache','false','--format','json','--stdin',file],input=code,capture_output=True)
 assert r.returncode in [0,1]
 return json.loads(r.stdout[r.stdout.index(b'{"metadata"'):])
a=normalized('rb',audio_report(old))
b=normalized('rb',audio_report(new))
assert a==b
print('AUDIO_LINT_MATCH',a)
