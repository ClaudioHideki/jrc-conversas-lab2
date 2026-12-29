"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-dc010004e-52431345606' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-3f05e2ca8' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52426088349
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='65ded9dd5e70219f95643815264c0c8f33d23c8d2d5557b0c5aa08ef0deed27a'
assert m['image_id']=='sha256:1c32fbab3bcc86f03234444b03f7f3bceb868edd78ba20e09af2294e739ccb5d'
assert __debug__ and m['source_tree']=='add505257da3c542d92dbec7d6267c5aeafe827d'
assert m['manifest_digest']=='sha256:0c2e84df0971f20699609fd9dca4135c0b0009483c09ce90c57f153685a46da6'
parent=SOURCE
for check_id,sha in [(52426088349,'0a48099cffb99248754ea4149e7db4c1f5e79dcb'),(52427066216,'e66295c141736e1c3c98624a071d5c2a134829e3'),(52431345606,'895a0277e8b5e12afb9ad7755ab55d41bd855337')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==BRANCH and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert api(API+'/commits/'+sha)['parents'][0]['sha']==parent
    parent=sha
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52431345606.validation.json',962289326,'3605e04333220556a7e082ab64c88a1a1aa43070bd8f9635d775c966cfea0f5f',5961))
assert m['archive_bytes']==869883513 and result['runtime']['source_sha']==SOURCE
assert result['qa_infrastructure']==parent and result['buildkit_digest']==m['manifest_digest']
assert result['build_manifest']==manifest and not result['registry_push'] and not result['production_deploy']
assert set(result['ui']['reviews'])=={'numbers','extensions','queues','ivr','audio','hours'}
assert result['run']==52431345606 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==47 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
assert result['ui']['authenticated'] and result['ui']['locale']=='pt-BR'
assert result['ui']['catalog_writes']==1 and result['ui']['manual_refresh']==result['ui']['reviews']
assert result['ui']['hub']==['queues','ivr'] and len(result['ui']['modules'])==13
assert sorted(result['ui']['assets'])==['ControlDeskPage-sd9DrCTj.js', 'dashboard-BOr4bRfS.js', 'dashboard-DyhlLjx2.css']
print('VERIFIED_QA',result['run'],result['product'],flush=True)
assert result['screenshots']['id']==962288331 and result['screenshots']['sha256']=='049f2b08da7ecc5449ae4e74f3d6ac0c9e20ad42b106e91c8bca142cafbbd9f0'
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
