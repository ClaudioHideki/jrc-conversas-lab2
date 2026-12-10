"""Immutable source and small additive delta only; no overlay or release approval."""
import hashlib,json,os,subprocess
from pathlib import Path
root=Path(os.environ['JRC_QA_PRODUCT']).resolve()
infra=Path(os.environ['JRC_QA_INFRASTRUCTURE']).resolve()
manifest=json.loads((infra/'script/cc_synthesis_metadata_qa/manifest.json').read_text())
def git(*args):return subprocess.check_output(['git',*args],cwd=root,text=True).strip()
assert os.environ['RUNNER_ENVIRONMENT']=='github-hosted'
assert os.environ['GITHUB_REPOSITORY']=='ClaudioHideki/jrc-conversas-lab2'
assert os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert os.environ['INFRASTRUCTURE_BRANCH']==manifest['infrastructure_branch']
assert os.environ['INFRASTRUCTURE_SHA']==os.environ['EXPECTED_INFRASTRUCTURE_SHA']
assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=infra,text=True).strip()==os.environ['INFRASTRUCTURE_SHA']
assert git('rev-parse','HEAD')==os.environ['PRODUCT_SHA']==manifest['product_sha']=='113c3be0d567147405c04181cbbcc50089a5146f'
assert git('rev-parse','HEAD^{tree}')==manifest['product_tree']=='6a002fe4709c61c529ff9ec541bbebba861b118f'
assert manifest['base_product_sha']=='cb8e2ba5f690248980bc084a101f74a7f67184da'
changed=set(git('diff','--name-only',manifest['base_product_sha'],'HEAD').splitlines())
assert changed==set(manifest['changed_paths']) and len(changed)==12
assert not git('diff','--name-only','--diff-filter=D',manifest['base_product_sha'],'HEAD')
assert not any(path.startswith(('app/javascript/','tests/playwright/','db/','lib/','enterprise/')) for path in changed)
assert not git('status','--porcelain')
assert len(manifest['files'])==104
for relative,row in manifest['files'].items():
    path=(root/relative).resolve()
    assert path.is_relative_to(root) and not (root/relative).is_symlink()
    assert hashlib.sha256(path.read_bytes()).hexdigest()==row['candidate_sha256'],relative
proof={'product_sha':manifest['product_sha'],'product_tree':manifest['product_tree'],
       'infrastructure_sha':os.environ['INFRASTRUCTURE_SHA'],'base_product_sha':manifest['base_product_sha'],
       'changed_paths':sorted(changed),'files':manifest['files'],'source_files':104,
       'frontend_and_migrations_unchanged':True,'no_overlay_applied':True,'whole_product_accepted':False}
Path('/tmp/cc-synthesis-source-identity.json').write_text(json.dumps(proof,indent=2)+'\n')
print(json.dumps({'source':manifest['product_sha'],'files':104,'changed_paths':12,'frontend_and_migrations_unchanged':True}))
