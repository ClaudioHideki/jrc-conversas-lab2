"""Existing native rules on the three changed Ruby paths, with an unchanged approved baseline."""
import hashlib,json,os,runpy,subprocess
from pathlib import Path
root=Path(os.environ['JRC_QA_PRODUCT']);infra=Path(os.environ['JRC_QA_INFRASTRUCTURE'])
runpy.run_path(str(infra/'script/cc_synthesis_runtime_qa/identity.py'))
os.chdir(root)
base='d534b739e618b6fc99d874fbc1db3205aeeb5b51'
for path in [*root.glob('.rubocop*.yml'),root/'script/jrc_call_center_lint.py']:
    relative=path.relative_to(root).as_posix()
    assert path.read_bytes()==subprocess.check_output(['git','show',base+':'+relative])
classify=runpy.run_path(str(root/'script/jrc_call_center_lint.py'))['classify']
paths=["lib/jrc_contact_center/audio_synthesis_schema_receipt.rb","db/migrate/20261211190000_create_contact_center_audio_synthesis.rb","app/models/jrc_contact_center/audio_synthesis_request.rb","app/models/jrc_contact_center/audio_synthesis_version.rb","app/services/jrc_contact_center/audio_synthesis_access.rb","app/services/jrc_contact_center/audio_synthesis_receipts.rb","app/services/jrc_contact_center/audio_synthesis_receive.rb","app/services/jrc_contact_center/audio_synthesis_generation.rb","app/services/jrc_contact_center/private_audio_blob.rb","app/services/jrc_contact_center/configuration_audit_snapshot.rb","app/services/jrc_contact_center/configuration_audit_query.rb","app/services/jrc_contact_center/audio_asset_filters.rb","app/services/jrc_contact_center/audio_uploads.rb","config/initializers/filter_parameter_logging.rb","app/services/jrc_contact_center/audio_synthesis_client.rb","app/models/jrc_contact_center/audio_version.rb","app/services/jrc_contact_center/audio_synthesis_bytes.rb","app/services/jrc_contact_center/audio_synthesis_origin.rb","app/services/jrc_contact_center/audio_synthesis_save.rb","app/services/jrc_contact_center/audio_copy_origin.rb","app/services/jrc_contact_center/audio_synthesis_presenter.rb","app/controllers/api/v1/accounts/jrc_contact_center/audio_synthesis_controller.rb","config/routes/jrc_contact_center.rb","spec/support/jrc_contact_center/audio_synthesis_context.rb","spec/services/jrc_contact_center/audio_synthesis_generation_spec.rb","spec/services/jrc_contact_center/audio_synthesis_client_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_operations_spec.rb","spec/services/jrc_contact_center/audio_synthesis_request_constraints_spec.rb","spec/services/jrc_contact_center/audio_synthesis_generation_concurrency_spec.rb","script/jrc_call_center_synthesis_schema_probe.rb"]
rows=[]
for path in paths:
    subprocess.run(['ruby','-c',path],check=True)
    old=subprocess.run(['git','show',base+':'+path],capture_output=True)
    assert old.returncode in (0,128)
    before=old.stdout.decode() if old.returncode==0 else ''
    current=(root/path).read_text()
    reports=[]
    for content in [before,current]:
        result=subprocess.run(['bundle','exec','rubocop','--stdin',path,'--format','json'],input=content,text=True,capture_output=True)
        assert result.returncode in (0,1),result.stderr
        report=json.loads(result.stdout)
        assert report['summary']['inspected_file_count']==len(report['files'])==1
        reports.append(report['files'][0]['offenses'])
    added,improved=classify(reports[0],reports[1],before,current)
    rows.append({'path':path,'baseline_SHA256':hashlib.sha256(before.encode()).hexdigest(),
                 'candidate_SHA256':hashlib.sha256(current.encode()).hexdigest(),
                 'baseline':reports[0],'candidate':reports[1],'new_offenses':added,'improved_metrics':improved})
Path('/tmp/cc-synthesis-rubocop.json').write_text(json.dumps(rows,indent=2)+'\n')
if any(offense['correctable'] for row in rows for offense in row['new_offenses']):
    subprocess.run(['python3','-B',str(infra/'script/cc_synthesis_runtime_qa/format_review.py')],check=True)
assert all(not row['new_offenses'] for row in rows),json.dumps(rows)
print(json.dumps({'Ruby_paths':len(paths),'new_offenses':0,'rules_unchanged':True}))
