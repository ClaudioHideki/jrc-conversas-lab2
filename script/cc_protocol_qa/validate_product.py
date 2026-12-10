"""Validate the exact source checkout; no overlay or local-copy inference."""
from pathlib import Path
import hashlib,json,os,subprocess
root=Path(os.environ['JRC_QA_PRODUCT']).resolve()
infra=Path(os.environ['JRC_QA_INFRASTRUCTURE']).resolve()
raw=(infra/'script/cc_protocol_qa/overlay.json').read_bytes()
manifest=json.loads(raw)
assert manifest['mode']=='direct_immutable_product_checkout_no_overlay_applied'
assert manifest['product_sha']=='3c25e85dbfcf5f9647621e4d3efae7dc0ec8ecf6'
assert manifest['candidate_product_sha']==os.environ['PRODUCT_SHA']=='64a2c1ee7dcde51922212e0d4d63c20d7f4ce154'
assert manifest['candidate_product_tree']=='c7a894b4dec3693dac2eafd1500441067b2e1f2d'
assert manifest['candidate_product_branch']=='codex/control-desk-native-nico-source-20261210'
assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip()==manifest['candidate_product_sha']
assert subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=root,text=True).strip()==manifest['candidate_product_tree']
assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=infra,text=True).strip()==os.environ['INFRASTRUCTURE_SHA']
assert not subprocess.check_output(['git','status','--porcelain'],cwd=root,text=True).strip()
assert len(manifest['files'])==68
for relative,row in manifest['files'].items():
    path=Path(relative)
    assert not path.is_absolute() and '..' not in path.parts
    assert hashlib.sha256((root/path).read_bytes()).hexdigest()==row['candidate_sha256'],relative
proof={'actual_product_sha':manifest['candidate_product_sha'],'actual_product_tree':manifest['candidate_product_tree'],
       'declared_product_branch':manifest['candidate_product_branch'],'infrastructure_sha':os.environ['INFRASTRUCTURE_SHA'],
       'baseline_sha':manifest['product_sha'],'source_manifest_sha256':hashlib.sha256(raw).hexdigest(),
       'selected_files':manifest['files'],'exact_complete_source_checkout':True,'no_overlay_applied':True,
       'synthetic_branch_label_for_existing_fixture_guards':'codex/control-desk-homologacao-20261202',
       'whole_product_accepted':False}
Path('/tmp/call-center-direct-product-identity.json').write_text(json.dumps(proof,indent=2)+'\n')
print(json.dumps({'exact_source':manifest['candidate_product_sha'],'complete_tree':manifest['candidate_product_tree'],'selected_files':68,'clean':True}))
