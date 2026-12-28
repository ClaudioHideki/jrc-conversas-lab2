import os,json,base64,hashlib,re
from urllib import request,parse,error
PACKAGE='claudiohideki/jrc-conversas-lab2'
REGISTRY='https://ghcr.io/v2/'+PACKAGE+'/'
NAME='ghcr.io/'+PACKAGE
TAG='hml-control-desk-fb3c5726-20261228-52352033128'
OLD_TAG='hml-control-desk-8a7ef044-20261228-52205287642'
OLD='sha256:2ca8810718fe35de72592f6c54a4cc3de2a60af48a196c3db8faafa5a5df587f'
OLD_CONFIG='sha256:8635c4efdff91a4e3354b6b9d242ffd4bb93058627fe49ad3f65b211dc85e36a'
ACCEPT=', '.join(['application/vnd.docker.distribution.manifest.v2+json','application/vnd.oci.image.manifest.v1+json','application/vnd.oci.image.index.v1+json','application/vnd.docker.distribution.manifest.list.v2+json'])
class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self,*args):return None
opener=request.build_opener(NoRedirect)
env=os.environ
def sha(data):return hashlib.sha256(data).hexdigest()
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

import subprocess,tempfile,sys,time,traceback
from pathlib import Path
SOURCE='fb3c57267f2c58d496c2e1c29986a7930e233470'
ID='sha256:355efe4b920a62dd800a189471736b43cee77e160807099fa724f733d36a31b3'
HML=NAME+':'+TAG
ROOT=Path(env['RUNNER_TEMP'])
TAG_HASH='e4ecf516486947121384d8c0281864ac39f90a6c84f96154f75ece3ef3d14070'
DIFF_HASH='16ea6722302c927acd24f4106a61cba4a5e5f1ce441a9875af2c7ef2f1e2fca6'
def run(*args,data=None):
    return subprocess.run(args,env={k:v for k,v in env.items() if k!='GH_TOKEN'},input=data,check=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=1200).stdout.decode().strip()

def inventory(t,after):
    rows=registry(t,'tags/list?n=5000')
    tags=sorted(rows['tags'])
    assert rows['name']==PACKAGE and 'latest' not in tags
    assert (TAG in tags)==after
    preserved=[s for s in tags if s!=TAG]
    assert len(preserved)==226 and sha('\n'.join(preserved).encode())==TAG_HASH
    d,m=registry(t,'manifests/'+OLD_TAG)
    assert d==OLD and m['config']['digest']==OLD_CONFIG
    assert registry(t,'manifests/'+OLD)==(d,m)
    print('TAG_INVENTORY',len(tags),'ROLLBACK_INTACT',d,flush=True)

def inspect(ref):
    img=json.loads(run('docker','image','inspect',ref))[0]
    assert img['Id']==ID and img['Os']=='linux' and img['Architecture']=='amd64'
    labels=img['Config']['Labels']
    assert labels['org.opencontainers.image.revision']==SOURCE
    assert labels['org.opencontainers.image.source']=='https://github.com/ClaudioHideki/jrc-conversas-lab2'
    assert labels['io.jrc.control-desk.native-run']=='52337808069'
    layers=img['RootFS']['Layers']
    assert len(layers)==13 and sha('\n'.join(layers).encode())==DIFF_HASH
    return img

def verify_remote(d):
    assert re.fullmatch('sha256:[a-f0-9]{64}',d) and d!=OLD
    t=token(False)
    inventory(t,True)
    bytag,m=registry(t,'manifests/'+TAG)
    assert bytag==d and registry(t,'manifests/'+d)==(d,m)
    assert m['schemaVersion']==2 and m['config']['digest']==ID and len(m['layers'])==13
    assert all(re.fullmatch('sha256:[a-f0-9]{64}',l['digest']) and l['size']>0 for l in m['layers'])
    return dict(reference=NAME+'@'+d,digest=d,tag=HML,config=ID,revision=SOURCE,platform='linux/amd64',layers=13,
                diff_ids_sha256=DIFF_HASH,bytes=sum(l['size'] for l in m['layers']),rollback=NAME+'@'+OLD,previous_tags=226,latest=False)

def promote():
    saved=env['IMAGE']
    assert saved==NAME+':sha-'+SOURCE and TAG=='hml-control-desk-fb3c5726-20261228-52352033128'
    m=json.loads((ROOT/'manifest.json').read_bytes())
    assert sha((ROOT/'manifest.json').read_bytes())==env['MANIFEST_HASH']
    assert inspect(saved)['RootFS']['Layers']==m['diff_ids']==json.loads((ROOT/'layers.json').read_bytes())['uncompressed_diff_ids']
    assert not run('docker','image','ls','-q','--filter','reference='+HML)
    run('docker','tag',ID,HML)
    inspect(HML)
    with tempfile.TemporaryDirectory(dir=ROOT) as directory:
        docker=['docker','--config',directory]
        run(*docker,'login','ghcr.io','-u',env['GITHUB_ACTOR'],'--password-stdin',data=(env['GH_TOKEN']+'\n').encode())
        t=token(True)
        inventory(t,False)
        registry(t,'manifests/'+TAG,absent=True)
        msg=run(*docker,'push',HML)
    found=re.findall(r'digest:\s*(sha256:[a-f0-9]{64})',msg)
    assert len(found)==1
    d=found[0]
    print('PUSH_OK',HML,d,flush=True)
    with open(env['GITHUB_OUTPUT'],'a') as f:f.write('digest='+d+'\n')
    print('PUBLISHED',json.dumps(verify_remote(d)))

def pull():
    d=env['PUBLISHED_DIGEST']
    receipt=verify_remote(d)
    ref=receipt['reference']
    assert ID not in run('docker','image','ls','--no-trunc','-q').splitlines()
    run('docker','pull','--platform','linux/amd64',ref)
    assert ref in inspect(ref)['RepoDigests']
    cmd='test "$(cat /app/.git_sha)" = "'+SOURCE+'" && test -f db/migrate/20261228151000_add_brd_report_keys_to_telephony_call_records.rb && test -f app/services/pabx/brd_extension_pages.rb && test -f public/vite/assets/ControlDeskPage-8LvmpGI0.js && test -f public/vite/assets/dashboard-DvHTN6Je.js && test -f public/vite/assets/dashboard-Blnrcytq.css && test ! -e script/brd_image && test ! -e .env && cat .git_sha'
    assert run('docker','run','--rm','--network','none','--read-only','--entrypoint','sh',ref,'-ec',cmd)==SOURCE
    assert receipt==verify_remote(d)
    print('PULL_OK',json.dumps(dict(fresh_pull=True,assets_verified=True,**receipt)))

if __name__=='__main__':
    try:
        if not __debug__:raise RuntimeError()
        assert env['GITHUB_REPOSITORY_ID']=='1402004925' and env['GITHUB_REPOSITORY']=='ClaudioHideki/jrc-conversas-lab2'
        assert env['RUNNER_ENVIRONMENT']=='github-hosted' and env['GITHUB_REF_NAME']=='codex/brd-ghcr-fb3c5726-52352033128'
        assert env['GITHUB_EVENT_NAME']=='push' and env['GITHUB_RUN_ATTEMPT']=='1' and env['SOURCE_SHA']==SOURCE
        {'push':promote,'pull':pull}[sys.argv[1]]()
    except Exception as exc:
        print('STOP',type(exc).__name__,getattr(exc,'code',None),[f.lineno for f in traceback.extract_tb(exc.__traceback__)])
        if isinstance(exc,subprocess.CalledProcessError):
            print('Docker',exc.args[0],(exc.stderr or b'').decode(errors='ignore').split('?')[0][:145])
        sys.exit(1)
