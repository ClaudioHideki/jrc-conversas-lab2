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

import os,collections
base='fb3c57267f2c58d496c2e1c29986a7930e233470'
# The approved Jade integration is a separate parent release (Actions 52806193312).
# Keep measuring the entire historical delta, and independently require all
# findings on those exact, disjoint files to match that parent line for line.
jade='13788935c2a1b42409016fd39cc4cc676cf2739e'
release='87610d89e8a8dfd232061e2ca977b635005befae'
def rev(expr):return subprocess.check_output(['git','rev-parse',expr],text=True).strip()
assert rev('HEAD~2')==jade and rev('HEAD~3')==release
def changed(a,b):return set(subprocess.check_output(['git','diff','--name-only',a,b,'--','*.rb','*.js','*.vue'],text=True).splitlines())
inherited=changed(release,jade)
assert len(inherited)==21 and not inherited.intersection(changed(base,release)|changed(jade,'HEAD^1'))
subprocess.run(['git','diff','--exit-code',jade,'HEAD^1','--',*sorted(inherited)],check=True)
approved=Path(os.environ['RUNNER_TEMP'])/'approved-jade'
subprocess.run(['git','worktree','add','--detach',str(approved),jade],check=True)
(approved/'node_modules').symlink_to(Path.cwd()/'node_modules',target_is_directory=True)
before=Path(os.environ['RUNNER_TEMP'])/'baseline'
subprocess.run(['git','worktree','add','--detach',str(before),base],check=True)
(before/'node_modules').symlink_to(Path.cwd()/'node_modules',target_is_directory=True)
env={**os.environ,'BUNDLE_GEMFILE':str(Path.cwd()/'Gemfile')}
def scan(kind,files,cwd):
 cmd=['bundle','exec','rubocop','--no-parallel','--cache','false','--format','json'] if kind=='rb' else ['node_modules/.bin/eslint','--format','json']
 result=subprocess.run(cmd+files,capture_output=True,cwd=cwd,env=env)
 assert result.returncode in (0,1),result.stderr[:320]
 return json.loads(result.stdout[result.stdout.index(b'{"metadata"' if kind=='rb' else b'[{'):])
def counters(kind,data):
 findings=collections.Counter()
 for row in (data['files'] if kind=='rb' else data):
  filename=Path(row.get('path') or row.get('filePath')).name.replace('NumberDesk.vue','PabxRoutingDesk.vue')
  for issue in row.get('offenses',row.get('messages',[])):
   findings[(filename,issue.get('cop_name') or issue.get('ruleId'),issue['severity'])]+=1
 return findings
def track_extracted_translator(original, current, before, baseline, after):
 # Compare the exact same lambda at its new location. No warning is suppressed.
 folder = Path('app/javascript/dashboard/routes/dashboard/jrcContactCenter/components')
 target = folder/'usePabxCatalogLabel.js'
 sources = [folder/'PabxCatalog.vue', folder/'PabxResourceSync.vue']
 rule = '@intlify/vue-i18n/no-dynamic-keys'
 call = 't(`JRC_CONTACT_CENTER.PABX_CATALOG.${key}`, args);'
 function = '(key, args = {}) =>'
 assert not (before/target).exists()
 assert subprocess.check_output(['git','hash-object',str(target)],text=True).strip()=='883eb614f89e465a5cb1e28535eb0bd129190c00'
 def finding(data,root,path):
  row, = [r for r in data if Path(r['filePath']).resolve()==(root/path).resolve()]
  warning, = [m for m in row['messages'] if m['ruleId']==rule]
  assert warning['severity']==1
  line=(root/path).read_text().splitlines()[warning['line']-1]
  assert line.strip() in (call, 'return '+function+' '+call)
  return warning['message'],warning['severity'],warning['ruleId'],warning.get('nodeType')
 exact=finding(current,Path.cwd(),target)
 assert baseline[(target.name,rule,1)]==0 and after[(target.name,rule,1)]==1
 for path in sources:
  assert finding(original,before,path)==exact
  prior=(before/path).read_text()
  assert prior.count('const label = '+function+'\n  '+call)==1
  assert call not in path.read_text() and "import { usePabxCatalogLabel } from './usePabxCatalogLabel';" in path.read_text()
  assert path.read_text().count('const label = usePabxCatalogLabel();')==1
  assert baseline[(path.name,rule,1)]==1 and after[(path.name,rule,1)]==0
  baseline[(path.name,rule,1)]-=1
 baseline[(target.name,rule,1)]+=1
 print('VERIFIED_LINT_MOVE',rule, 'two identical translation calls -> one',target,exact,flush=True)

violations={}
delta=subprocess.check_output(['git','diff','--name-only',base,'HEAD^1']).decode().splitlines()
for kind,(files,digest) in checks.items():
 prior=scan(kind,files,before)
 assert normalized(kind,prior)==digest
 print('BASELINE_MATCH',kind,digest)
 new=sorted(set(files)|{p for p in delta if p.endswith('.rb' if kind=='rb' else ('.vue','.js'))})
 old=[f.replace('PabxRoutingDesk.vue','NumberDesk.vue') for f in new if (before/f.replace('PabxRoutingDesk.vue','NumberDesk.vue')).is_file()]
 assert not (before/'app/services/pabx/brd_removal_checks.rb').exists()
 assert all(not (before/f).exists() for f in set(new)-set(old) if not f.endswith('/PabxRoutingDesk.vue'))
 original=scan(kind,old,before)
 base_findings=counters(kind,original)
 current=scan(kind,new,'.')
 after=counters(kind,current)
 print('DELTA_RAW',kind,len(new),base_findings.total(),after.total(),dict(after-base_findings),flush=True)
 if kind=='js':
  track_extracted_translator(original,current,before,base_findings,after)
 original_added=after-base_findings
 print('HISTORICAL_DELTA',kind,original_added.total(),dict(original_added),flush=True)
 inherited_paths=sorted(inherited.intersection(new))
 assert len(inherited_paths)==(17 if kind=='rb' else 4)
 assert set(inherited_paths).isdisjoint(files)
 assert len({Path(p).name for p in inherited_paths})==len(inherited_paths)
 assert {Path(p).name for p in inherited_paths}.isdisjoint(Path(p).name for p in set(new)-set(inherited_paths))
 for p in inherited_paths:assert Path(p).read_bytes()==(approved/p).read_bytes()
 inherited_before=scan(kind,[p for p in inherited_paths if (before/p).exists()],before)
 inherited_parent=scan(kind,inherited_paths,approved)
 inherited_now=scan(kind,inherited_paths,'.')
 assert normalized(kind,inherited_parent)==normalized(kind,inherited_now)
 assert counters(kind,inherited_parent)==counters(kind,inherited_now)
 prior_jade=counters(kind,inherited_before)
 approved_jade=counters(kind,inherited_parent)
 assert prior_jade<=base_findings and approved_jade<=after
 assert original_added >= (approved_jade-prior_jade)
 print('JADE_PARENT_MATCH',kind,len(inherited_paths),prior_jade.total(),approved_jade.total(),(approved_jade-prior_jade).total(),flush=True)
 base_findings=base_findings-prior_jade+approved_jade
 added=after-base_findings
 assert original_added==added+(approved_jade-prior_jade)
 # Strict no-new-finding check against the immediate product parent too.
 touched=sorted(changed(jade,'HEAD^1').intersection(new))
 assert touched and set(touched).isdisjoint(inherited_paths)
 parent_lint=counters(kind,scan(kind,[p for p in touched if (approved/p).exists()],approved))
 product_lint=counters(kind,scan(kind,touched,'.'))
 print('INDIVIDUAL_LINT',kind,len(touched),parent_lint.total(),product_lint.total(),dict(product_lint-parent_lint),flush=True)
 assert product_lint<=parent_lint
 print('DELTA',kind,len(new),base_findings.total(),after.total(),dict(added),flush=True)
 if added:
  violations[kind]=added
  for row in (current['files'] if kind=='rb' else current):
   name=Path(row.get('path') or row.get('filePath')).name
   for x in row.get('offenses',row.get('messages',[])):
    rule=x.get('cop_name') or x.get('ruleId')
    if (name,rule,x['severity']) in added:print('NEW_LINT',kind,name,x.get('line') or x['location']['line'],rule,x.get('message','')[:112],flush=True)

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

assert not violations,violations
