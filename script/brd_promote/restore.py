"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-6e122657c-52564786315' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-6e122657c' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52527321340
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='b9c235d388a168912cce2036f7553d540e4bb459240af96d0a59e6c224d5df9a'
assert m['image_id']=='sha256:94775d72ec494b27764a265d0af8b1010876632cb78bfeeb9fd451d1025aab9b'
assert __debug__ and m['source_tree']=='8c37d4921c0ad099c6914fdefeb9caaddb73af77'
assert m['manifest_digest']=='sha256:5f36acd3ed722abda7b2c54f46ecf3f85fd7e23c1970bb236d2a33953faa9d2b'
history=['3acb0f3bcfb043a5b4135bddfa2db455ccf34913', '1d3114fc1354696a5ea59d71020d481404f986d1', '67a11395eddb7d319bbb8c60b9f593f7eb78cbc8', '75dd6490ff6757f88f5c1c8f605a771a08f9270b']
for i, commit in enumerate(history):
    upstream=api(API+'/commits/'+commit)['parents']
    assert [item['sha'] for item in upstream]==[SOURCE]+([history[i-1]] if i else [])
parent=SOURCE
for check_id,sha in [(52527321340, '3acb0f3bcfb043a5b4135bddfa2db455ccf34913'), (52548821137, '67a11395eddb7d319bbb8c60b9f593f7eb78cbc8'), (52564786315, '75dd6490ff6757f88f5c1c8f605a771a08f9270b')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==BRANCH and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert check['run_attempt']==1 and sha in history
    assert parent==SOURCE or history.index(sha)>history.index(parent)
    parent=sha
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52564786315.validation.json',966231132,'8b74a569185ea31f87c10878a1ec2afa3f6c3cf5d3a918a85364d1acfe347e51',6411))
assert m['archive_bytes']==869872594 and result['runtime']['source_sha']==SOURCE
assert result['qa_infrastructure']==parent and result['buildkit_digest']==m['manifest_digest']
assert result['build_manifest']==manifest and not result['registry_push'] and not result['production_deploy']
assert set(result['ui']['reviews'])=={'numbers','extensions','queues','ivr','audio','hours'}
assert result['run']==52564786315 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==50 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
assert result['ui']['authenticated'] and result['ui']['locale']=='pt-BR'
assert result['ui']['catalog_writes']==1 and result['ui']['manual_refresh']==result['ui']['reviews']
assert result['ui']['hub']==['queues','ivr'] and len(result['ui']['modules'])==13
assert sorted(result['ui']['assets'])==['ControlDeskPage-B4blY1wa.js', 'dashboard-9Wttn52f.js', 'dashboard-zvSqNAD7.css']
print('VERIFIED_QA',result['run'],result['product'],flush=True)
assert result['screenshots']['id']==966229568 and result['screenshots']['sha256']=='4ab8f28b3ac96e69827bef7cc740226ab17ac50972447ca2c02346862c186aa7'
assert result['ui']['batch']==dict(preserved=1,linked=1,created_inactive=8,provider_applied=False,writes=1)
assert result['runtime']['runtime_files_verified']==10851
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
