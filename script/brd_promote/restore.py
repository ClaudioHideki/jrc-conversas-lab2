"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-d1872d767-52793922886' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-d1872d767' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52786749328
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='fccda4df417a5dac589049f0280bd00108dd72c868ba7361d9f490313ebde11f'
assert m['image_id']=='sha256:80ff9aa052e0b97b7ae8032aa6b4888dd853422b1324d0db04fed80f2214cd8f'
assert __debug__ and m['source_tree']=='9324d8f13681e2af25bb89cb0aa28090ae73820e'
assert m['manifest_digest']=='sha256:61b12b7063ac364cb9a34aadd31a2862ed9c84d0cfbf0b930968c2af697669b8'
history=['9b35de4bd7a7cbbf575b8f00f5498ca63dc8110a', 'a3e02441a9e7ccd6c9e1725640da5f423d5f42e4', '30c821a3cd0d00fcd24bcddc3a407853f8e8a61e']
for i, commit in enumerate(history):
    upstream=api(API+'/commits/'+commit)['parents']
    assert [item['sha'] for item in upstream]==[SOURCE]+([history[i-1]] if i else [])
parent=SOURCE
for check_id,sha in [(52786749328, '9b35de4bd7a7cbbf575b8f00f5498ca63dc8110a'), (52788345701, 'a3e02441a9e7ccd6c9e1725640da5f423d5f42e4'), (52793922886, '30c821a3cd0d00fcd24bcddc3a407853f8e8a61e')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==BRANCH and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert check['run_attempt']==1 and sha in history
    assert parent==SOURCE or history.index(sha)>history.index(parent)
    parent=sha
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52793922886.validation.json',972861190,'55dbe14e7f033d90b1c4f9dab32ce41ba843539e7ca37765d7e3f44492b5d697',7072))
assert m['archive_bytes']==870374047 and result['runtime']['source_sha']==SOURCE
assert result['qa_infrastructure']==parent and result['buildkit_digest']==m['manifest_digest']
assert result['build_manifest']==manifest and not result['registry_push'] and not result['production_deploy']
assert set(result['ui']['reviews'])=={'numbers','extensions','queues','ivr','audio','hours'}
assert result['run']==52793922886 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==62 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
assert {'operadora','operadora-did'} <= set(result['ui']['screens'])
assert result['ui']['authenticated'] and result['ui']['locale']=='pt-BR'
assert result['ui']['catalog_writes']==1 and result['ui']['manual_refresh']==result['ui']['reviews']
assert result['ui']['hub']==['queues','ivr'] and len(result['ui']['modules'])==13
assert sorted(result['ui']['assets'])==['ControlDeskPage-DZkuE4hE.js', 'dashboard-By6_0Hy_.css', 'dashboard-COa5C29F.js']
assert set(result['ui']['unified'])=={'queues','extensions','numbers','ivr'}
assert result['platform']=='linux/amd64' and result['layers']==13
print('VERIFIED_QA',result['run'],result['product'],flush=True)
assert result['screenshots']['id']==972860168 and result['screenshots']['sha256']=='a825f2159eb800b6600b03ff9c22c32a99b1469d2a8f4c450217de9f446de2ad'
assert result['ui']['batch']==dict(preserved=1,linked=1,created_inactive=8,provider_applied=False,writes=1)
assert result['runtime']['runtime_files_verified']==10857
assert 'isolated Dokploy init db:chatwoot_prepare twice with sentinel' in result['verified']
assert 'DID scope/display and localized T, no guessed target' in result['verified']
assert 'browser database upgraded from 6e122657c, init repeated and configuration preserved' in result['verified']
assert {'Rails', 'Sidekiq job + timezone', 'migration 20261228151000 down/up x2 with sentinel'} <= set(result['verified'])
build_jobs=api(API+'/actions/runs/'+build+'/jobs')['jobs']
assert len(build_jobs)==1 and build_jobs[0]['conclusion']=='success'
assert any(step['name']=='Init and repeat on empty PostgreSQL and real predecessor before archiving' and step['conclusion']=='success' for step in build_jobs[0]['steps'])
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
