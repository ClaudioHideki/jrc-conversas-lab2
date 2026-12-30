"""Independent authenticated retrieval on a clean, hosted Linux runner."""
import store
from store import API, REPO, P, SOURCE, RUN, TAG, BRANCH, RELEASE, digest, recover, denied, CHUNK, gate, api
import hashlib, json, os, re, sys, zipfile

build=os.environ['BUILD_ID']
prefix=f'jrc-conversas-amd64-{SOURCE[:12]}-{build}'
assets={a['name']:a for a in gate()['assets']}
assert os.environ['GITHUB_REF_NAME']=='codex/brd-hml-85f0f47d7' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
ref=api(API+'/actions/runs/'+build)
assert ref['head_branch']=='codex/brd-hml-85f0f47d7' and ref['conclusion']=='success'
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
assert m['run']==int(build) and m['infra_sha']==ref['head_sha'] and m['source_validation']==52837901738
assert m['tag']==TAG and m['archive']==prefix+'.tar.gz' and m['platform']=='linux/amd64' and not m['registry_push']
assert m['archive_load_verified'] and m['private_recovery_verified'] and 0<len(m['parts'])<=32
if sys.argv[1]=='recover':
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
else:
    assert sys.argv[1]=='report' and (P/'manifest.json').read_bytes()==raw
    store.PREFIX=prefix+'-qa-'+RUN
    evidence=P/'evidence'
    shots=sorted(f.name for f in evidence.glob('*.png'))
    assert len(shots)>=14 and all(re.fullmatch('[a-z0-9-]+.png',s) for s in shots)
    with zipfile.ZipFile(P/'evidence.zip','x',compression=zipfile.ZIP_DEFLATED) as z:
        for s in shots:
            data=(evidence/s).read_bytes()
            assert data.startswith(b'\x89PNG\r\n\x1a\n') and len(data)>10000
            z.writestr(s,data)
    source=json.loads((P/'runtime-source-assets.json').read_bytes())
    assert source['source_sha']==SOURCE and source['runtime_files_verified']>1000
    details=json.loads((evidence/'results.json').read_bytes())
    expected=set('operacao painel filas agentes ramais ura audios pabx monitor troncos fluxograma simulador participantes relatorio monitor-mobile numbers hours pauses closures distribution permissions recordings approvals general integrations'.split())
    modules='dashboard contacts crm/dashboard jrc-campanhas customers/active-contacts relationship projetos service-desk nico-helpdesk whatsapp-connections flows reports/overview approvals/inbox'.split()
    expected.update('modulo-'+path.replace('/','-') for path in modules)
    expected.update({'sync-numbers','sync-ivr','sync-extensions','sync-queues','sync-audio','sync-hours','editar-numero'})
    assert sorted(details['reviews'])==['audio','extensions','hours','ivr','numbers','queues']
    assert details['catalog_writes']==1 and details['hub']==['queues','ivr']
    assert details['manual_refresh']==details['reviews']
    expected.update({'brd-consulta','brd-revisao'})
    assert details['batch']==dict(preserved=1,linked=1,created_inactive=8,provider_applied=False,writes=1)
    expected.update({'filas-revisao','filas-vinculadas','horarios-grupos'})
    expected.update('vincular-fila editar-fila nova-fila editar-ramal novo-ramal nova-ura confirmar-ura confirmar-numero adicionar-numero editar-numero-pabx'.split())
    assert sorted(details['unified'])==['extensions','ivr','numbers','queues']
    assert len(expected)==60
    expected.update({'operadora','operadora-did'})
    assert len(expected)==62
    expected.update({'delegada-cartao','delegada-operadora','delegada-did'})
    assert len(expected)==65
    expected.update({'individual-login','individual-menu'})
    assert len(expected)==67 and sorted(details['screens'])==sorted(expected)
    assert details['individual']==dict(logins=4,reads=8,exits=4,pending=1)
    assert details['delegatedUser']==dict(id=4,superadmin=False,native_settings=False,codes=['A054','A055'],commands=0)
    assert sorted(name+'.png' for name in details['screens'])==shots
    assert details['cards']==16 and len(set(details['sections']))==16
    assert details['authenticated'] and details['locale']=='pt-BR' and details['javascript_errors']==0
    assert sorted(details['modules'])==sorted(modules) and details['exports']==['CSV','XLSX']
    print('VERIFIED_SCREEN_INDEX',len(shots),'MODULES',len(modules))
    shot_info,_=store.put('.evidence.zip',(P/'evidence.zip').read_bytes(),'application/zip')
    result=dict(build_manifest=manifest,manifest_sha256=digest(raw),archive_sha256=m['archive_sha256'],image_id=m['image_id'],
        buildkit_digest=m['manifest_digest'],layers=m['layers'],platform=m['platform'],run=int(RUN),build_run=int(build),
        product=SOURCE,qa_infrastructure=os.environ['GITHUB_SHA'],screenshots=shot_info,runtime=source,ui=details,storage=json.loads((P/'layers.json').read_bytes()),
        verified=['fresh docker load','browser database upgraded from 6e122657c, init repeated and configuration preserved','identity and rootfs','native runtime','PostgreSQL + Redis on internal network',
        'Rails','Sidekiq job + timezone','Backoffice OCR and PDF','migration 20261228151000 down/up x2 with sentinel',
        'synthetic audio decode','authenticated pt-BR','delegated non-SuperAdmin user 4, A054 and A055, no commands','provider simulation only','4 distinct 2FA sessions, A054 twice per person, 4 local logouts, 1 pending account without a card','migration 20261229184000 applied','queue batch and mixed links verified via browser and SQL','routing directories and filters','DID scope/display and localized T, no guessed target','isolated Dokploy init db:chatwoot_prepare twice with sentinel'],registry_push=False,production_deploy=False)
    report,_=store.put('.validation.json',(json.dumps(result,indent=2)+'\n').encode(),'application/json')
    print('QA_RESULT',json.dumps(result))
    print('QA_BYTES',m['manifest_digest'],m['image_id'],m['archive_sha256'],m['archive_bytes'],m['layers'])
    print('QA_EVIDENCE',shot_info['id'],shot_info['sha256'],len(shots))
    print('RECEIPT',json.dumps(report))
