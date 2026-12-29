"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-2d9016d96-52590481915' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-2d9016d96' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52583414000
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='83e4b135a290fdb7e90e5561cc2b8c1060c16c4616f5ed0c5cb7b3b430c4dcda'
assert m['image_id']=='sha256:10a6abe10aa05a207b18a213630e3de413065afe46cf10b84f2f629f18f9080a'
assert __debug__ and m['source_tree']=='f20ed27a3211ae7434e05fefd59dcb191465effd'
assert m['manifest_digest']=='sha256:c43303481bc1a5aa8fa5a24445179ee45137cb8573591de52e7a2ea7969aced2'
history=['3aad95e796584e2b8720a25b0d32561b19072450', '7d830b440de4d6bf152e66905303a472d3fb1445', '0f926b5f798bd85938c4fbd4089ea65c6e2d5334', '8a0e15273cf3c66e9e727d92cc1b7ef437a5b7df']
for i, commit in enumerate(history):
    upstream=api(API+'/commits/'+commit)['parents']
    assert [item['sha'] for item in upstream]==[SOURCE]+([history[i-1]] if i else [])
parent=SOURCE
for check_id,sha in [(52583414000, '3aad95e796584e2b8720a25b0d32561b19072450'), (52585009938, '7d830b440de4d6bf152e66905303a472d3fb1445'), (52590481915, '8a0e15273cf3c66e9e727d92cc1b7ef437a5b7df')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==BRANCH and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert check['run_attempt']==1 and sha in history
    assert parent==SOURCE or history.index(sha)>history.index(parent)
    parent=sha
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52590481915.validation.json',966921253,'cb01b0620a51d4d3cb2f34b53a9be19d67b72977bc764448b4f31d917ded3ac6',6726))
assert m['archive_bytes']==869891281 and result['runtime']['source_sha']==SOURCE
assert result['qa_infrastructure']==parent and result['buildkit_digest']==m['manifest_digest']
assert result['build_manifest']==manifest and not result['registry_push'] and not result['production_deploy']
assert set(result['ui']['reviews'])=={'numbers','extensions','queues','ivr','audio','hours'}
assert result['run']==52590481915 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==60 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
assert result['ui']['authenticated'] and result['ui']['locale']=='pt-BR'
assert result['ui']['catalog_writes']==1 and result['ui']['manual_refresh']==result['ui']['reviews']
assert result['ui']['hub']==['queues','ivr'] and len(result['ui']['modules'])==13
assert sorted(result['ui']['assets'])==['ControlDeskPage-_yPLHkp0.js', 'dashboard-CDi4TtUz.js', 'dashboard-DsLKodAy.css']
assert set(result['ui']['unified'])=={'queues','extensions','numbers','ivr'}
assert result['platform']=='linux/amd64' and result['layers']==13
print('VERIFIED_QA',result['run'],result['product'],flush=True)
assert result['screenshots']['id']==966920819 and result['screenshots']['sha256']=='1d588c049db18ba2fe45a08c403708005d4df2f7097fc65b30f73256f63d3b46'
assert result['ui']['batch']==dict(preserved=1,linked=1,created_inactive=8,provider_applied=False,writes=1)
assert result['runtime']['runtime_files_verified']==10853
assert 'isolated Dokploy init db:chatwoot_prepare twice with sentinel' in result['verified']
assert 'DID scope/display and localized T, no guessed target' in result['verified']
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
