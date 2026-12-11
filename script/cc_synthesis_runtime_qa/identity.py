"""Immutable source and small additive delta only; no overlay or release approval."""
import hashlib,json,os,subprocess
from pathlib import Path
root=Path(os.environ['JRC_QA_PRODUCT']).resolve()
infra=Path(os.environ['JRC_QA_INFRASTRUCTURE']).resolve()
manifest=json.loads((infra/'script/cc_synthesis_runtime_qa/manifest.json').read_text())
def git(*args):return subprocess.check_output(['git',*args],cwd=root,text=True).strip()
assert os.environ['RUNNER_ENVIRONMENT']=='github-hosted'
assert os.environ['GITHUB_REPOSITORY']=='ClaudioHideki/jrc-conversas-lab2'
assert os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert os.environ['INFRASTRUCTURE_BRANCH']==manifest['infrastructure_branch']
assert os.environ['INFRASTRUCTURE_SHA']==os.environ['EXPECTED_INFRASTRUCTURE_SHA']
assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=infra,text=True).strip()==os.environ['INFRASTRUCTURE_SHA']
assert git('rev-parse','HEAD')==os.environ['PRODUCT_SHA']==manifest['product_sha']=='9b4d41984af18b495010a8ba5982a3124d986a5f'
assert git('rev-parse','HEAD^{tree}')==manifest['product_tree']=='4990ca369893f3668897957c40d17e696b5e8379'
assert manifest['base_product_sha']=='d534b739e618b6fc99d874fbc1db3205aeeb5b51'
changed=set(git('diff','--name-only',manifest['base_product_sha'],'HEAD').splitlines())
assert changed==set(manifest['changed_paths']) and len(changed)==38
assert not git('diff','--name-only','--diff-filter=D',manifest['base_product_sha'],'HEAD')
assert not any(path.startswith(('app/javascript/','tests/playwright/','enterprise/')) for path in changed)
assert sorted(path for path in changed if path.startswith('db/migrate/'))==['db/migrate/20261211190000_create_contact_center_audio_synthesis.rb']
assert sorted(path for path in changed if path.startswith('db/functions/'))==['db/functions/20261211190000_contact_center_audio_synthesis.sql']
assert not git('status','--porcelain')
assert len(manifest['files'])==132
for relative,row in manifest['files'].items():
    path=(root/relative).resolve()
    assert path.is_relative_to(root) and not (root/relative).is_symlink()
    assert hashlib.sha256(path.read_bytes()).hexdigest()==row['candidate_sha256'],relative
proof={'product_sha':manifest['product_sha'],'product_tree':manifest['product_tree'],
       'infrastructure_sha':os.environ['INFRASTRUCTURE_SHA'],'base_product_sha':manifest['base_product_sha'],
       'changed_paths':sorted(changed),'files':manifest['files'],'source_files':132,
       'frontend_unchanged':True,'prospective_migration':20261211190000,'no_overlay_applied':True,'whole_product_accepted':False}
Path('/tmp/cc-synthesis-source-identity.json').write_text(json.dumps(proof,indent=2)+'\n')
print(json.dumps({'source':manifest['product_sha'],'files':132,'changed_paths':38,'frontend_unchanged':True,'prospective_migration':20261211190000}))
