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
BRANCH = 'codex/control-desk-hml-ghcr-20261218'
SOURCE = '9bda3acb50a25ced057ef87a7016ceb354dc55d0'
BUILD = 'f084be71a94190630db925cf560fef2e9e629c4c'
BUILD_RUN = 50291092065
CHECK = '3baa242ceab7100d96deb80e35f504de9b4d171c'
CHECK_RUN = 50299097594
PACKAGE = REPO.lower()
REGISTRY = 'https://ghcr.io/v2/' + PACKAGE + '/'
NAME = 'ghcr.io/' + PACKAGE
TAG = 'hml-control-desk-9bda3acb-20261218-50291092065'
HML = NAME + ':' + TAG
SAVED = NAME + ':sha-' + SOURCE
ID = 'sha256:1cda637ce8d0559e99213bb90ce8efd15f1dfd769a18b3d534b725d174f6cc87'
OLD_TAG = 'sha-0da15be236ba43fcfc01ec0f65877321bcf0a38d'
OLD = 'sha256:8f7bc5df140f57106a2fdcffcab212bda5e9b3068d19a8190aed9b89481b4ed8'
OLD_CONFIG = 'sha256:bd3180f5372b490be273598f74cf2dafb6f2760b087140cf7c2782158d227a9c'
TAGS_HASH = 'a91e2e657fc5b2b1bc5655d46519227d8e2118d8420ceeed22b1a9ca7d616e0a'
MANIFEST_ID = 901059542
MANIFEST_SHA = '88402e4a48dfc33bac08cdcef24840434d36e47fb43ecb7b326cb0220f5b99e7'
ARCHIVE_SHA = 'f1a1ba2a27c492884d4dba25049739752093246368ec03fcd21242333843a1d5'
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
    for branch, head in [(BRANCH,env['EXPECTED_SHA']),('codex/control-desk-visual-consolidada-20261217',SOURCE),('main','e372e2392fe6b936c7404b926df6b70689ac3b65'),('codex/control-desk-visual-image-ci-20261217',BUILD)]:
        assert github('/git/ref/heads/'+branch)['object']['sha'] == head
    checks=[
        (BUILD_RUN,BUILD,'success',{'image_candidate':'success'}),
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
        if run_id!=BUILD_RUN: assert r['head_branch']==BRANCH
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
    assert m['image_bytes']==2179427495 and m['platform']=='linux/amd64' and m['archive_sha256']==ARCHIVE_SHA and m['archive_bytes']==869312271
    assert m['smoke_passed'] and m['full_ui']==8 and m['archive_load_verified'] and m['private_recovery_verified']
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
    assert image['Config']['Labels']['io.jrc.control-desk.native-run']=='50289854558'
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
    print('JRC_CHECK Docker storage bytes',local['bytes'],'original runner bytes',2179427495,flush=True)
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
    assert len(previous)==204 and sha('\n'.join(previous).encode())==TAGS_HASH
    previous_digest,old=registry(t,'manifests/'+OLD_TAG)
    assert previous_digest==OLD and old['config']['digest']==OLD_CONFIG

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
                rollback=OLD,previous_tags=204,compressed_layers=sum(p['size'] for p in manifest['layers']),**local)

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
