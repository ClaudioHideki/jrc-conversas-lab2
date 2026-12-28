"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-d53ee2b9e-52391301407' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-dbf585be1' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52385066371
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='09a72cb02c32feb512722228bcfc49d2e5b5c52dacab032ca9bda278a7953a2e'
assert m['image_id']=='sha256:55702d0f6cfb93362e55000c2e99d12490e08a97904d19943d0846100a0d62b4'
assert __debug__ and m['source_tree']=='624d2c06e6f3a3dd4bee94a6f54475cc1de967d2'
assert m['manifest_digest']=='sha256:f8ccb1271d856ec6bcbf30e66d92aab3347a1fd15c596d5b680e9cb2c4bafc37'
parent=SOURCE
for check_id,sha in [(52385066371,'cdea8942f1b9c05e2375316a33586b16f7ccddf5'),(52386395087,'4e1f56618773839a1953ae32cb4d4f421c8e9923'),(52391301407,'5b07dd38a26e25fb8186534a4f6f480fd974b83a')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==BRANCH and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert api(API+'/commits/'+sha)['parents'][0]['sha']==parent
    parent=sha
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52391301407.validation.json',961063812,'bb540773ca390435e2b16e09f01e2409034c284f5ab120797c222801d34ddecc',5037))
assert result['qa_infrastructure']==parent and result['buildkit_digest']==m['manifest_digest']
assert result['build_manifest']==manifest and not result['registry_push'] and not result['production_deploy']
assert set(result['ui']['reviews'])=={'numbers','extensions','queues','ivr'}
assert result['run']==52391301407 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==43 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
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
