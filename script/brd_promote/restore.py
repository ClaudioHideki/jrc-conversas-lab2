"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-fb3c5726-52352033128' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-candidate-2812' and ref['conclusion']=='success'
assert ref['head_sha']==os.environ['BUILD_COMMIT'] and ref['event']=='push'
def retrieve(name, ident, checksum, size):
    a=assets[name]
    assert a['id']==ident and a['url']==API+'/releases/assets/'+str(ident) and a['state']=='uploaded'
    assert a['digest']=='sha256:'+checksum and a['size']==size and 0<size<=CHUNK
    denied(a['url'])
    raw=recover(a,size)
    assert digest(raw)==checksum
    return raw

manifest=prefix+'.manifest.json'
raw=retrieve(manifest,int(os.environ['MANIFEST_ID']),os.environ['MANIFEST_HASH'],assets[manifest]['size'])
m=json.loads(raw)
assert m['source_sha']==SOURCE and m['source_branch']==BRANCH and m['repository']==REPO and m['release_id']==RELEASE
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52337808069
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='dde003acd4e468250ba2f184efa568ba83c14fe32330dcee69571d21adc48fc8'
assert m['image_id']=='sha256:355efe4b920a62dd800a189471736b43cee77e160807099fa724f733d36a31b3'
for check_id,branch,sha in [(52352033128,'codex/brd-image-qa-2812','5ebfbdf1dc4f7d25d0a66d200f024ea1bd28fc65'),(52347530959,'codex/brd-final-ci-2812','12159b24e28bacb3b48b4cf00f25d8e5d491758e')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==branch and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert api(API+'/commits/'+sha)['parents'][0]['sha']==SOURCE
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52352033128.validation.json',960013764,'1219806ab4037d139ad92219d67f2921905419caf353c0d4aebb08f2e5aca5c8',4839))
assert result['run']==52352033128 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==38 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
assert result['ui']['authenticated'] and result['ui']['locale']=='pt-BR'
print('VERIFIED_QA',result['run'],result['product'],flush=True)
assert sys.argv[1]=='recover'
if __debug__:
    (P/'manifest.json').write_bytes(raw)
    whole=hashlib.sha256()
    with (P/'image.tar.gz').open('xb') as f:
        for i,item in enumerate(m['parts'],1):
            assert item['name']==prefix+f'.tar.gz.part{i:03d}'
            chunk=retrieve(item['name'],item['id'],item['sha256'],item['bytes'])
            f.write(chunk)
            whole.update(chunk)
            del chunk
            print('VERIFIED_PART',i,flush=True)
        assert f.tell()==m['archive_bytes'] and whole.hexdigest()==m['archive_sha256']
    print('VERIFIED_ARCHIVE',m['archive_sha256'],m['archive_bytes'])
