"""Existing native rules on the three changed Ruby paths, with an unchanged approved baseline."""
import hashlib,json,os,runpy,subprocess
from pathlib import Path
root=Path(os.environ['JRC_QA_PRODUCT']);infra=Path(os.environ['JRC_QA_INFRASTRUCTURE'])
runpy.run_path(str(infra/'script/cc_synthesis_metadata_qa/identity.py'))
os.chdir(root)
base='cb8e2ba5f690248980bc084a101f74a7f67184da'
for path in [*root.glob('.rubocop*.yml'),root/'script/jrc_call_center_lint.py']:
    relative=path.relative_to(root).as_posix()
    assert path.read_bytes()==subprocess.check_output(['git','show',base+':'+relative])
classify=runpy.run_path(str(root/'script/jrc_call_center_lint.py'))['classify']
paths=['app/controllers/api/v1/accounts/jrc_contact_center/audio_synthesis_controller.rb',
       'config/routes/jrc_contact_center.rb',
       'spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_configuration_spec.rb']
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
assert all(not row['new_offenses'] for row in rows),json.dumps(rows)
print(json.dumps({'Ruby_paths':3,'new_offenses':0,'rules_unchanged':True}))
