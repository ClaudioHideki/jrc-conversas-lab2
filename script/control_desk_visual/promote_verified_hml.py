"""One archived linux/amd64 release candidate, a single previously unused LAB2 homologation tag."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import traceback
from urllib import error, parse, request

REPO = 'ClaudioHideki/jrc-conversas-lab2'
API = 'https://api.github.com/repos/' + REPO
BRANCH = 'codex/control-desk-cards-ghcr-20261218'
SOURCE = 'b433ac32f145f56575abd5f232d0f0c53bfcbff8'
BUILD = '3f07593715b84cb7dfa0f20923d90afed18c8f50'
BUILD_RUN = 50324848157
CHECK = '3baa242ceab7100d96deb80e35f504de9b4d171c'
CHECK_RUN = 50299097594
PACKAGE = REPO.lower()
REGISTRY = 'https://ghcr.io/v2/' + PACKAGE + '/'
NAME = 'ghcr.io/' + PACKAGE
TAG = 'hml-control-desk-b433ac32-20261218-50324848157'
HML = NAME + ':' + TAG
SAVED = NAME + ':sha-' + SOURCE
ID = 'sha256:ce6b8f7c05b8908f545d7e12d6b7d530407b1d0e723242de6b23060bc5775aaf'
LEGACY_TAG = 'sha-0da15be236ba43fcfc01ec0f65877321bcf0a38d'
LEGACY = 'sha256:8f7bc5df140f57106a2fdcffcab212bda5e9b3068d19a8190aed9b89481b4ed8'
LEGACY_CONFIG = 'sha256:bd3180f5372b490be273598f74cf2dafb6f2760b087140cf7c2782158d227a9c'
OLD_TAG = 'hml-control-desk-9bda3acb-20261218-50291092065'
OLD = 'sha256:5a04f8e9ec58667ef44f33de6c22073a7ffddc0ded075912cee1870478318902'
OLD_CONFIG = 'sha256:1cda637ce8d0559e99213bb90ce8efd15f1dfd769a18b3d534b725d174f6cc87'
BASE_SOURCE = '9bda3acb50a25ced057ef87a7016ceb354dc55d0'
PREVIOUS_PROMOTION = 'codex/control-desk-hml-ghcr-20261218'
TAGS_HASH = '51bebaa042041abae3c2c9af8bfdede74a94b25e26e71c284549ff86a8f860d5'
MANIFEST_ID = 901801357
MANIFEST_SHA = 'a7c105f2d500524f07a1aa0d803364ce46c4c504e54454205e9696d4cc3ecfde'
ARCHIVE_SHA = 'c476a084f7599b9b4355ea9a4f1c780c37038e3372ab27ad5091341657f5930a'
ACCEPT = ', '.join(('application/vnd.docker.distribution.manifest.v2+json',
                   'application/vnd.docker.distribution.manifest.list.v2+json',
                   'application/vnd.oci.image.manifest.v1+json', 'application/vnd.oci.image.index.v1+json'))
env = os.environ
TEMP = Path(env['RUNNER_TEMP'])
ARCHIVE = TEMP / 'validated-image.tar.gz'
DIGEST = re.compile(r'sha256:[a-f0-9]{64}')
clean_env = {k: v for k, v in env.items() if k not in ('GH_TOKEN','GITHUB_TOKEN','GHCR_TOKEN')}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def run(*args, data=None):
    return subprocess.check_output(args, input=data, stderr=subprocess.PIPE, env=clean_env).decode().strip()

class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self,*args):
        return None

opener = request.build_opener(NoRedirect)
def github(path, binary=False):
    assert path.startswith('/') and '..' not in path
    headers = {'Authorization': 'Bearer ' + env['GH_TOKEN'], 'Cache-Control':'no-cache',
               'Accept': 'application/octet-stream' if binary else 'application/vnd.github+json'}
    try:
        result = opener.open(request.Request(API + path, headers=headers), timeout=90)
    except error.HTTPError as ex:
        assert binary and ex.code == 302
        location = ex.headers['Location']
        u = parse.urlsplit(location)
        assert u.scheme == 'https' and u.netloc == 'release-assets.githubusercontent.com'
        result = opener.open(location,timeout=90)
    if binary:
        return result
    with result:
        return json.load(result)

def authorize():
    assert env['GITHUB_REPOSITORY'] == REPO and env['GITHUB_REPOSITORY_ID'] == '1402004925'
    assert env['GITHUB_ACTIONS'] == 'true' and env['RUNNER_ENVIRONMENT'] == 'github-hosted'
    assert env['GITHUB_EVENT_NAME'] == 'workflow_dispatch' and env['GITHUB_RUN_ATTEMPT'] == '1'
    assert env['GITHUB_REF'] == 'refs/heads/' + BRANCH and env['GITHUB_SHA'] == env['EXPECTED_SHA']
    assert env['TARGET'] == TAG and env['SOURCE_SHA'] == SOURCE and env['RUNNER_OS'] == 'Linux'
    assert env['RUNNER_ARCH'] == 'X64' and not env.get('DOCKER_HOST') and not env.get('DOCKER_CONTEXT')
    assert run('git','rev-parse','HEAD') == SOURCE and run('git','diff','--name-only','HEAD') == ''
    assert run('git','-C','../promotion','rev-parse','HEAD') == env['EXPECTED_SHA']
    assert run('git','-C','../promotion','status','--porcelain') == ''
    assert shutil.disk_usage(TEMP).free >= 8*1024**3

def evidence():
    for branch, head in [(BRANCH,env['EXPECTED_SHA']),('codex/control-desk-visual-consolidada-20261217',BASE_SOURCE),('codex/control-desk-cards-20261218',SOURCE),('main','e372e2392fe6b936c7404b926df6b70689ac3b65'),('codex/control-desk-visual-image-ci-20261217',BUILD)]:
        assert github('/git/ref/heads/'+branch)['object']['sha'] == head
    first='68aeb59c591d54203742488e97d2d1743f5e2d46'
    files=['ROADMAP.md','TASKS.md','docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md','app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue','app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js']
    for revision, parent, names in [(first,BASE_SOURCE,files),(SOURCE,first,files[-2:])]:
        change=github('/commits/'+revision)
        assert change['sha']==revision and [p['sha'] for p in change['parents']]==[parent]
        assert sorted(f['filename'] for f in change['files'])==sorted(names)
    checks=[
        (BUILD_RUN,BUILD,'success',{'image_candidate':'success'}),
        (50322013879,'ccd6100e9f62f4c9b0f8e45435355086996ed0f8','success',{'browser_validation':'success'}),
        (50322044891,'ca057bd03eaa3b1808ecc8e0871de853d0d6124b','success',{'isolated_lab2':'success'}),
        (50300654779,'b2e5e2cc945d9cccacbb7fe5d4b73ef949d355f4','success',{'promote':'success','verify':'success'}),
        (CHECK_RUN,CHECK,'failure',{'regression':'success','frontend':'failure'}),
        (50299513391,'f6810875e417db059b9c28913168237574315e3b','failure',{'frontend':'failure'}),
        (50299860402,'370258c838868d7458e37773444f3482a608f798','success',{'frontend':'success'}),
    ]
    for run_id,commit,status,expected in checks:
        phase='/actions/runs/'+str(run_id)
        r=github(phase)
        assert r['head_sha']==commit and r['conclusion']==status and r['run_attempt']==1
        assert r['repository']['full_name']==r['head_repository']['full_name']==REPO
        assert r['event']=='workflow_dispatch' and r['path']=='.github/workflows/teste-runner.yml'
        assert r['head_branch']=={BUILD_RUN:'codex/control-desk-visual-image-ci-20261217',
            50322013879:'codex/control-desk-visual-browser-ci-20261217',
            50322044891:'codex/control-desk-visual-five-ci-20261218'}.get(run_id,PREVIOUS_PROMOTION)
        jobs=github(phase+'/jobs?per_page=100')['jobs']
        assert len(jobs)==len(expected) and {j['name']:j['conclusion'] for j in jobs}==expected
        for j in jobs:
            assert j['steps']
            if j['conclusion']=='success':
                optional=[('Identify the public failing test without exporting the report','skipped')] if run_id==50299860402 else []
                assert [(s['name'],s['conclusion']) for s in j['steps'] if s['conclusion']!='success']==optional
            else:
                assert j['name']=='frontend'
                assert [s['name'] for s in j['steps'] if s['conclusion']=='failure']==['WhatsApp delivery and inbox reconnect regressions']
    d=github('/releases/486916125')
    assert d['id']==486916125 and d['draft'] is True and d['published_at'] is None
    assert d['tag_name']=='control-desk-visual-storage-20261217-50139356019'
    assets={item['id']:item for item in d['assets']}
    assert assets[MANIFEST_ID]['digest']=='sha256:'+MANIFEST_SHA
    with github('/releases/assets/'+str(MANIFEST_ID),True) as f:
        raw=f.read(65536)
    assert sha(raw)==MANIFEST_SHA and len(raw)==assets[MANIFEST_ID]['size']
    m=json.loads(raw)
    assert m['source_sha']==SOURCE and m['infra_sha']==BUILD and m['run']==BUILD_RUN and m['image_id']==ID
    assert m['tag']==SAVED and m['repository']==REPO and m['release_id']==d['id']
    assert m['image_bytes']==2179438612 and m['platform']=='linux/amd64' and m['archive_sha256']==ARCHIVE_SHA and m['archive_bytes']==869300075
    assert m['smoke_passed'] and m['full_ui']==8 and m['archive_load_verified'] and m['private_recovery_verified']
    assert m['administrator_cards']==15 and m['administrator_links']==m['agent_cards']==8
    assert m['native_run']==50322044891 and m['browser_run']==50322013879
    assert m['manifest_digest']=='sha256:5c21fe00536ca705309fa2d73e06f873fa3b596b16bcf03b803f13e3ce319922'
    assert m['blocked_originals']==5 and m['original_passes']==0 and m['independent_public_passes']==5
    assert len(m['parts'])==4 and sum(p['bytes'] for p in m['parts'])==m['archive_bytes']
    for i,p in enumerate(m['parts'],1):
        asset=assets[p['id']]
        assert asset['name']==p['name']==m['archive']+'.part%03d'%i
        assert asset['size']==p['bytes'] and asset['digest']=='sha256:'+p['sha256'] and asset['state']=='uploaded'
    return m

def download():
    m=evidence()
    assert not run('docker','image','ls','-q','--filter','reference='+NAME+':*')
    os.umask(0o077)
    whole=hashlib.sha256()
    with ARCHIVE.open('xb') as target:
        for p in m['parts']:
            part=hashlib.sha256()
            n=0
            with github('/releases/assets/'+str(p['id']),True) as f:
                for block in iter(lambda: f.read(1024**2),b''):
                    n+=len(block)
                    assert n<=p['bytes']
                    part.update(block)
                    whole.update(block)
                    target.write(block)
            assert n==p['bytes'] and part.hexdigest()==p['sha256']
    assert ARCHIVE.stat().st_size==m['archive_bytes'] and whole.hexdigest()==ARCHIVE_SHA
    print('JRC_CHECK archive verified',ARCHIVE_SHA)

def inspect(ref):
    image=json.loads(run('docker','image','inspect',ref))[0]
    assert image['Id']==ID and image['Os']=='linux' and image['Architecture']=='amd64'
    assert image['Config']['Labels']['org.opencontainers.image.revision']==SOURCE
    assert image['Config']['Labels']['io.jrc.control-desk.native-run']=='50322044891'
    assert image['RootFS']['Layers'] and all(DIGEST.fullmatch(i) for i in image['RootFS']['Layers'])
    assert run('docker','run','--pull=never','--network','none','--read-only','--rm','--entrypoint','cat',ID,'/app/.git_sha')==SOURCE
    run('docker','run','--pull=never','--network','none','--read-only','--rm','--entrypoint','test',ID,'!','-e','/app/script/precimech_hotfix')
    return {'id':ID,'layer_hash':sha('\n'.join(image['RootFS']['Layers']).encode()),
            'layers':len(image['RootFS']['Layers']),'bytes':image['Size']}

def verify_layers():
    # Docker's local storage size may vary after export and import. Check the
    # actual byte streams against the config digest from the original smoke.
    import tarfile
    import gzip
    with tarfile.open(ARCHIVE,'r:gz') as ar:
        descriptor,=json.load(ar.extractfile('manifest.json'))
        assert descriptor['RepoTags']==[SAVED]
        config_bytes=ar.extractfile(descriptor['Config']).read()
        assert 'sha256:'+sha(config_bytes)==ID
        config=json.loads(config_bytes)
        assert config['architecture']=='amd64' and config['os']=='linux'
        assert config['config']['Labels']['org.opencontainers.image.revision']==SOURCE
        wanted=config['rootfs']['diff_ids']
        paths=descriptor['Layers']
        assert wanted and len(paths)==len(wanted)
    verified={}
    def measure(stream):
        h=hashlib.sha256()
        size=0
        while block:=stream.read(1024**2):
            size+=len(block)
            assert size<8*1024**3
            h.update(block)
        return 'sha256:'+h.hexdigest(),size
    # Read the payload once in archive order. Never extract layer paths to disk.
    with tarfile.open(ARCHIVE,'r:gz') as ar:
        for entry in ar:
            if entry.name not in paths: continue
            assert entry.isfile() and entry.name not in verified
            raw=ar.extractfile(entry)
            signature=raw.peek(4)[:4]
            if signature.startswith(b'\x1f\x8b'):
                with gzip.GzipFile(fileobj=raw,mode='rb') as stream:
                    verified[entry.name]=measure(stream)
            elif signature==b'\x28\xb5\x2f\xfd':
                with tempfile.TemporaryFile(dir=TEMP) as z:
                    shutil.copyfileobj(raw,z)
                    z.seek(0)
                    with subprocess.Popen(['zstd','-dc'],stdin=z,stdout=subprocess.PIPE,env=clean_env) as child:
                        verified[entry.name]=measure(child.stdout)
                        assert child.wait()==0
            else:
                verified[entry.name]=measure(raw)
    assert [verified[p][0] for p in paths]==wanted
    total=sum(verified[p][1] for p in paths)
    assert 0<total<8*1024**3
    print('JRC_CHECK verified layer streams',len(wanted),total,flush=True)
    return wanted

def load():
    with ARCHIVE.open('rb') as f:
        assert hashlib.file_digest(f,'sha256').hexdigest()==ARCHIVE_SHA
    run('gzip','-t',str(ARCHIVE))
    run('docker','image','load','--input',str(ARCHIVE))
    local=inspect(SAVED)
    print('JRC_CHECK Docker storage bytes',local['bytes'],'original runner bytes',2179438612,flush=True)
    assert 0<local['bytes']<8*1024**3
    wanted=verify_layers()
    assert local['layers']==len(wanted) and local['layer_hash']==sha('\n'.join(wanted).encode())
    assert json.loads(run('docker','image','inspect',SAVED))[0]['RootFS']['Layers']==wanted
    print('JRC_CHECK loaded',json.dumps(local))
    (TEMP/'original.json').write_text(json.dumps(local))

def token(write):
    scope='repository:'+PACKAGE+(':pull,push' if write else ':pull')
    url='https://ghcr.io/token?'+parse.urlencode({'service':'ghcr.io','scope':scope})
    headers={}
    if write:
        auth=base64.b64encode((env['GITHUB_ACTOR']+':'+env['GH_TOKEN']).encode()).decode()
        headers['Authorization']='Basic '+auth
    with opener.open(request.Request(url,headers=headers),timeout=30) as res:
        return json.load(res)['token']

def registry(t, path, absent=False):
    req=request.Request(REGISTRY+path,headers={'Authorization':'Bearer '+t,'Accept':ACCEPT,'Cache-Control':'no-cache'})
    try:
        with opener.open(req,timeout=45) as r:
            assert not absent and r.status==200 and not r.headers.get('Link')
            body=r.read(4*1024**2)
            if path.startswith('manifests/'):
                digest='sha256:'+sha(body)
                assert r.headers['Docker-Content-Digest']==digest
                return digest,json.loads(body)
            return json.loads(body)
    except error.HTTPError as exc:
        if not absent or exc.code!=404: raise
        assert {e['code'] for e in json.load(exc)['errors']}=={'MANIFEST_UNKNOWN'}

def inventory(t, published):
    tags=registry(t,'tags/list?n=5000')
    assert tags['name']==PACKAGE and (TAG in tags['tags'])==published
    previous=sorted(s for s in tags['tags'] if s!=TAG)
    assert len(previous)==210 and sha('\n'.join(previous).encode())==TAGS_HASH
    previous_digest,old=registry(t,'manifests/'+OLD_TAG)
    assert previous_digest==OLD and old['config']['digest']==OLD_CONFIG
    assert registry(t,'manifests/'+OLD)==(OLD,old)
    legacy_digest,legacy=registry(t,'manifests/'+LEGACY_TAG)
    assert legacy_digest==LEGACY and legacy['config']['digest']==LEGACY_CONFIG

def verify_remote(digest,local):
    assert DIGEST.fullmatch(digest) and digest!=OLD
    t=token(False)
    inventory(t,True)
    by_tag,manifest=registry(t,'manifests/'+TAG)
    assert by_tag==digest and registry(t,'manifests/'+digest)==(digest,manifest)
    assert manifest['schemaVersion']==2 and manifest['config']['digest']==local['id']==ID
    assert len(manifest['layers'])==local['layers']>0
    assert all(DIGEST.fullmatch(p['digest']) and p['size']>0 for p in manifest['layers'])
    return dict(tag=HML,digest=digest,source=SOURCE,platform='linux/amd64',archive_sha256=ARCHIVE_SHA,
                rollback=OLD,previous_tags=210,compressed_layers=sum(p['size'] for p in manifest['layers']),**local)

def push():
    evidence()
    local=inspect(SAVED)
    assert json.loads((TEMP/'original.json').read_text())==local
    assert not run('docker','image','ls','-q','--filter','reference='+HML)
    run('docker','tag',ID,HML)
    assert inspect(HML)==local
    with tempfile.TemporaryDirectory(dir=TEMP) as directory:
        docker=['docker','--config',directory]
        run(*docker,'login','ghcr.io','-u',env['GITHUB_ACTOR'],'--password-stdin',data=(env['GH_TOKEN']+'\n').encode())
        t=token(True)
        inventory(t,False)
        registry(t,'manifests/'+TAG,absent=True)
        output=run(*docker,'push',HML)
    found=re.findall(r'digest:\s*(sha256:[a-f0-9]{64})',output)
    assert len(found)==1
    digest=found[0]
    print('JRC_CHECK pushed',HML,digest,flush=True)
    with open(env['GITHUB_OUTPUT'],'a') as f:
        f.write('digest='+digest+'\nlayer_hash='+local['layer_hash']+'\n')
    print('JRC_RECEIPT '+json.dumps(verify_remote(digest,local)))

def pull():
    digest=env['PUBLISHED_DIGEST']
    assert DIGEST.fullmatch(digest) and digest!=OLD
    assert not run('docker','image','ls','--no-trunc','--quiet','--filter','reference='+NAME+':*')
    assert ID not in run('docker','image','ls','--no-trunc','--quiet').splitlines()
    t=token(False)
    assert registry(t,'manifests/'+TAG)[0]==digest and registry(t,'manifests/'+digest)[1]['config']['digest']==ID
    ref=NAME+'@'+digest
    run('docker','pull','--platform','linux/amd64',ref)
    local=inspect(ref)
    assert local['layer_hash']==env['EXPECTED_LAYERS']
    receipt=verify_remote(digest,local)
    print('JRC_RECEIPT '+json.dumps(dict(fresh_pull=True,**receipt)))

if __name__=='__main__':
    try:
        if not __debug__: raise RuntimeError('Assertions required')
        authorize()
        {'download':download,'load':load,'push':push,'pull':pull}[sys.argv[1]]()
    except Exception as exc:
        print('JRC_STOP',type(exc).__name__,getattr(exc,'code',None),[i.lineno for i in traceback.extract_tb(exc.__traceback__) if i.filename==__file__])
        sys.exit(1)
