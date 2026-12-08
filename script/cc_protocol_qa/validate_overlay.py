"""Exclusive disposable QA overlay; never runs on Windows or a shared database."""
from pathlib import Path
import hashlib,json,os,re,subprocess,sys
SOURCE='bccc5c25552ce0bffd5572a682e063320a086198'
BRANCH='codex/control-desk-protocol-qa-20261208'
ALLOWED=["app/services/jrc_customers/customer360.rb","app/services/jrc_relationship/customer_timeline.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_native_context_spec.rb","app/services/jrc_customers/audit_timeline.rb","app/services/jrc_customers/timeline_query.rb","spec/services/jrc_customers/timeline_query_spec.rb"]
def require(value,message):
    if not value: raise RuntimeError(message)
def git(*args):
    return subprocess.check_output(['git',*args],text=True).strip()
require(sys.platform=='linux' and os.environ.get('GITHUB_ACTIONS')=='true' and os.environ.get('RUNNER_ENVIRONMENT')=='github-hosted','Owned Linux GitHub runner required')
require(os.environ.get('GITHUB_REPOSITORY')=='ClaudioHideki/jrc-conversas-lab2' and os.environ.get('GITHUB_REPOSITORY_ID')=='1402004925','Repository mismatch')
require(os.environ.get('GITHUB_REF_NAME')==BRANCH and os.environ.get('GITHUB_EVENT_NAME')=='workflow_dispatch','Exclusive QA dispatch required')
infra=os.environ['INFRASTRUCTURE_SHA']
require(re.fullmatch('[0-9a-f]{40}',infra) and os.environ['GITHUB_SHA']==infra and os.environ['EXPECTED_INFRASTRUCTURE_SHA']==infra,'Infrastructure identity mismatch')
require(git('rev-parse','HEAD')==SOURCE,'Immutable product checkout required')
directory=Path(os.environ['JRC_QA_INFRASTRUCTURE'])/'script/cc_protocol_qa'
manifest=json.loads((directory/'manifest.json').read_text())
patch=directory/'candidate.patch'
require(manifest['product_sha']==SOURCE and manifest['qa_branch']==BRANCH,'Manifest identity mismatch')
require({row['path'] for row in manifest['files']}==set(ALLOWED) and len(manifest['files'])==6,'Overlay file scope changed')
require(hashlib.sha256(patch.read_bytes()).hexdigest()==manifest['patch_sha256'],'Overlay patch hash mismatch')
if '--apply' in sys.argv:
    require(not git('status','--porcelain'),'Clean disposable product checkout required before overlay')
    for row in manifest['files']:
        require((not Path(row['path']).exists()) if row['base_sha256'] is None else hashlib.sha256(Path(row['path']).read_bytes()).hexdigest()==row['base_sha256'],'Base source bytes changed')
    subprocess.run(['git','apply','--check',str(patch)],check=True)
    subprocess.run(['git','apply',str(patch)],check=True)
require(set(git('diff','--name-only').splitlines()).union(git('ls-files','--others','--exclude-standard').splitlines())==set(ALLOWED),'Unexpected product change')
for row in manifest['files']:
    require(hashlib.sha256(Path(row['path']).read_bytes()).hexdigest()==row['overlay_sha256'],'Reviewed test bytes changed')
subprocess.run(['git','diff','--check'],check=True)
proof={'product_sha':SOURCE,'infrastructure_sha':infra,'patch_sha256':manifest['patch_sha256'],'reviewed_test_only_overlay':False,'application_code_changed':True,'native_308_accepted':False,'external_provider_homologated':False,'files':manifest['files']}
Path('/tmp/call-center-protocol-overlay.json').write_text(json.dumps(proof,indent=2)+'\n')
print(json.dumps(proof))
