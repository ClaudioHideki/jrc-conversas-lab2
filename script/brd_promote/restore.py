"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-ghcr-87610d89e-52811597845' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-87610d89e' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52804283249
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
assert len(m['parts'])==4 and m['layers']==13
assert m['archive_sha256']=='309b85cecb8d5157e4316a90533b4f11b1f9768dda5b3590054becf34ec5c8db'
assert m['image_id']=='sha256:04d54deaa637c52da29acc623b8dff13ceb3aeb61f863452ade31f6715ad2872'
assert __debug__ and m['source_tree']=='810812441c5299b4ef557b16b45e6dbf448869fa'
assert m['manifest_digest']=='sha256:f24877e5ebb5cffe5b974c7370d2a19ad112133430904a480cb01868839ac045'
history=['3db8ce1462040bd0d884cb30bdb02838a10193dd', '1c835c33c2cf2e7ef53c198752f6721445fa675c', '97b5fc63a70630239f1ffa9f7440f707e1f99b12']
for i, commit in enumerate(history):
    upstream=api(API+'/commits/'+commit)['parents']
    assert [item['sha'] for item in upstream]==[SOURCE]+([history[i-1]] if i else [])
parent=SOURCE
for check_id,sha in [(52804283249, '3db8ce1462040bd0d884cb30bdb02838a10193dd'), (52805944113, '1c835c33c2cf2e7ef53c198752f6721445fa675c'), (52811597845, '97b5fc63a70630239f1ffa9f7440f707e1f99b12')]:
    check=api(API+'/actions/runs/'+str(check_id))
    assert check['head_branch']==BRANCH and check['head_sha']==sha and check['conclusion']=='success'
    assert check['event']=='push' and check['repository']['id']==1402004925
    assert check['run_attempt']==1 and sha in history
    assert parent==SOURCE or history.index(sha)>history.index(parent)
    parent=sha
assert api(API+'/commits/'+os.environ['GITHUB_SHA'])['parents'][0]['sha']==SOURCE
result=json.loads(retrieve(prefix+'-qa-52811597845.validation.json',973362884,'5bfcf33b4574f51c1cac38b433041c4f8a4d96a78157e874e5be064b5aaa3142',7599))
assert m['archive_bytes']==870363537 and result['runtime']['source_sha']==SOURCE
assert result['qa_infrastructure']==parent and result['buildkit_digest']==m['manifest_digest']
assert result['build_manifest']==manifest and not result['registry_push'] and not result['production_deploy']
assert set(result['ui']['reviews'])=={'numbers','extensions','queues','ivr','audio','hours'}
assert result['run']==52811597845 and result['product']==SOURCE and result['build_run']==int(build)
assert result['manifest_sha256']==digest(raw) and result['archive_sha256']==m['archive_sha256']
assert result['storage']['uncompressed_diff_ids']==m['diff_ids'] and result['image_id']==m['image_id']
assert len(result['ui']['screens'])==65 and result['ui']['cards']==16 and result['ui']['javascript_errors']==0
assert {'operadora','operadora-did'} <= set(result['ui']['screens'])
assert {'delegada-cartao','delegada-operadora','delegada-did'} <= set(result['ui']['screens'])
assert result['ui']['delegatedUser']==dict(id=4,superadmin=False,native_settings=False,codes=['A054','A055'],commands=0)
assert result['ui']['authenticated'] and result['ui']['locale']=='pt-BR'
assert result['ui']['catalog_writes']==1 and result['ui']['manual_refresh']==result['ui']['reviews']
assert result['ui']['hub']==['queues','ivr'] and len(result['ui']['modules'])==13
assert sorted(result['ui']['assets'])==['ControlDeskPage-DZkuE4hE.js', 'dashboard-By6_0Hy_.css', 'dashboard-COa5C29F.js']
assert set(result['ui']['unified'])=={'queues','extensions','numbers','ivr'}
assert result['platform']=='linux/amd64' and result['layers']==13
print('VERIFIED_QA',result['run'],result['product'],flush=True)
assert result['screenshots']['id']==973360925 and result['screenshots']['sha256']=='4dbbbdcc4b433ab6f835b065ace631a3f9e5bac81a8e9286f2ca1f5e3f66ba09'
assert result['ui']['batch']==dict(preserved=1,linked=1,created_inactive=8,provider_applied=False,writes=1)
assert result['runtime']['runtime_files_verified']==10858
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
