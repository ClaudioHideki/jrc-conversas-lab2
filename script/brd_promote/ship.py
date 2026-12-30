import os,json,base64,hashlib,re
from urllib import request,parse,error
PACKAGE='claudiohideki/jrc-conversas-lab2'
REGISTRY='https://ghcr.io/v2/'+PACKAGE+'/'
NAME='ghcr.io/'+PACKAGE
TAG='hml-control-desk-85f0f47d7-20261230-52844696054'
PREV_TAG='hml-control-desk-87610d89e-20261230-52811597845'
PREV='sha256:f9f90cb984457a1041df898a6b61c2058b3d248a437d389bd148450a1c7ac4ac'
PREV_CONFIG='sha256:04d54deaa637c52da29acc623b8dff13ceb3aeb61f863452ade31f6715ad2872'
EARLIER_TAG='hml-control-desk-d1872d767-20261230-52793922886'
EARLIER='sha256:c008240a568bdbd8527055297c9b8916f304d6430500d262fcf673f69e712c50'
EARLIER_CONFIG='sha256:80ff9aa052e0b97b7ae8032aa6b4888dd853422b1324d0db04fed80f2214cd8f'
FALLBACK_TAG='hml-control-desk-dbc3a2b62-20261229-52602558066'
FALLBACK='sha256:914dcfe8ff12cdcef3e590aeb8d4e40ab3b2c2ec866cdffe098043c1fae123c4'
FALLBACK_CONFIG='sha256:e03b688ffbb11610a8326a51b746982f66adb76e7248bae1f6b1957b9ce12cd4'
PRIOR_TAG='hml-control-desk-2d9016d96-20261229-52590481915'
PRIOR='sha256:a3ef6365a8c5153759c8b986eb84fbb869146fb35657819d1270c1c558d55931'
PRIOR_CONFIG='sha256:10a6abe10aa05a207b18a213630e3de413065afe46cf10b84f2f629f18f9080a'
OLD_TAG='hml-control-desk-6e122657c-20261229-52564786315'
OLD='sha256:13273018e3a3b5da4991689292f2f4b149081d82aeb5119cdcfc96f5475ea289'
OLD_CONFIG='sha256:94775d72ec494b27764a265d0af8b1010876632cb78bfeeb9fd451d1025aab9b'
OLDER_TAG='hml-control-desk-cd92dce78-20261229-52517752758'
OLDER='sha256:1b4f837730c5fe11d8f54623e9b0c8492a35a87e52f47abb7a3310c0f2138b9f'
OLDER_CONFIG='sha256:8886717e8519cd12a7903cba7747216c2211ba534e0e8a68300882fb96e17a31'
STABLE_TAG='hml-control-desk-dc010004e-20261229-52431345606'
STABLE='sha256:651344fca5ea3a87a53ade388b115b4e135ccf5a32362e93d17fb05892f15f93'
STABLE_CONFIG='sha256:1c32fbab3bcc86f03234444b03f7f3bceb868edd78ba20e09af2294e739ccb5d'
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
SOURCE='85f0f47d72126a20085edb0ede0e774b2ac8210c'
ID='sha256:4cf32a627bef431bc8a2c0b0716f938df12debbbbe51e95dc2c57b63acbd4103'
HML=NAME+':'+TAG
ROOT=Path(env['RUNNER_TEMP'])
TAG_HASH='1b8b63305c913dd83aa5d57fb2517592343051eda0a48dd597f99eb555dcafda'
DIFF_HASH='84384cc2e2f3ffc6607b063fb96c5f8517f77e107f1b2af1c4fdbd6dd1b2e2b4'
def run(*args,data=None):
    return subprocess.run(args,env={k:v for k,v in env.items() if k!='GH_TOKEN'},input=data,check=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=1200).stdout.decode().strip()

def inventory(t,after):
    rows=registry(t,'tags/list?n=5000')
    tags=sorted(rows['tags'])
    assert rows['name']==PACKAGE and 'latest' not in tags
    assert (TAG in tags)==after
    preserved=[s for s in tags if s!=TAG]
    assert len(preserved)==238 and sha('\n'.join(preserved).encode())==TAG_HASH
    prior_d,prior_m=registry(t,'manifests/'+PREV_TAG)
    assert prior_d==PREV and prior_m['config']['digest']==PREV_CONFIG
    assert registry(t,'manifests/'+PREV)==(prior_d,prior_m)
    print('PREVIOUS_HML_INTACT',prior_d,flush=True)
    earlier_d,earlier_m=registry(t,'manifests/'+EARLIER_TAG)
    assert earlier_d==EARLIER and earlier_m['config']['digest']==EARLIER_CONFIG
    assert registry(t,'manifests/'+EARLIER)==(earlier_d,earlier_m)
    fallback_d,fallback_m=registry(t,'manifests/'+FALLBACK_TAG)
    assert fallback_d==FALLBACK and fallback_m['config']['digest']==FALLBACK_CONFIG
    assert registry(t,'manifests/'+FALLBACK)==(fallback_d,fallback_m)
    prev_d,prev_m=registry(t,'manifests/'+PRIOR_TAG)
    assert prev_d==PRIOR and prev_m['config']['digest']==PRIOR_CONFIG
    assert registry(t,'manifests/'+PRIOR)==(prev_d,prev_m)
    d,m=registry(t,'manifests/'+OLD_TAG)
    assert d==OLD and m['config']['digest']==OLD_CONFIG
    assert registry(t,'manifests/'+OLD)==(d,m)
    older,prior=registry(t,'manifests/'+OLDER_TAG)
    assert older==OLDER and prior['config']['digest']==OLDER_CONFIG
    assert registry(t,'manifests/'+OLDER)==(older,prior)
    stable,manifest=registry(t,'manifests/'+STABLE_TAG)
    assert stable==STABLE and manifest['config']['digest']==STABLE_CONFIG
    assert registry(t,'manifests/'+STABLE)==(stable,manifest)
    print('PREVIOUS_DOKPLOY_INTACT',stable,flush=True)
    print('TAG_INVENTORY',len(tags),'ROLLBACK_INTACT',prior_d,flush=True)

def inspect(ref):
    img=json.loads(run('docker','image','inspect',ref))[0]
    assert img['Id']==ID and img['Os']=='linux' and img['Architecture']=='amd64'
    labels=img['Config']['Labels']
    assert labels['org.opencontainers.image.revision']==SOURCE
    assert labels['org.opencontainers.image.source']=='https://github.com/ClaudioHideki/jrc-conversas-lab2'
    assert labels['io.jrc.control-desk.native-run']=='52837901738'
    layers=img['RootFS']['Layers']
    assert len(layers)==13 and sha('\n'.join(layers).encode())==DIFF_HASH
    return img

def verify_remote(d):
    assert re.fullmatch('sha256:[a-f0-9]{64}',d) and d not in (OLD,PREV,EARLIER,FALLBACK,PRIOR,OLDER,STABLE)
    t=token(False)
    inventory(t,True)
    bytag,m=registry(t,'manifests/'+TAG)
    assert bytag==d and registry(t,'manifests/'+d)==(d,m)
    assert m['schemaVersion']==2 and m['config']['digest']==ID and len(m['layers'])==13
    assert all(re.fullmatch('sha256:[a-f0-9]{64}',l['digest']) and l['size']>0 for l in m['layers'])
    return dict(reference=NAME+'@'+d,digest=d,tag=HML,config=ID,revision=SOURCE,platform='linux/amd64',layers=13,
                diff_ids_sha256=DIFF_HASH,bytes=sum(l['size'] for l in m['layers']),previous_hml=NAME+'@'+PREV,rollback=NAME+'@'+PREV,stable=NAME+'@'+STABLE,previous_tags=238,latest=False)

def promote():
    saved=env['IMAGE']
    assert saved==NAME+':sha-'+SOURCE and TAG=='hml-control-desk-85f0f47d7-20261230-52844696054'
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
    cmd='test "$(cat /app/.git_sha)" = "'+SOURCE+'" && test -f db/migrate/20261228151000_add_brd_report_keys_to_telephony_call_records.rb && test -f app/services/pabx/brd_extension_pages.rb && test -f public/vite/assets/ControlDeskPage-B5t5tr6m.js && grep -qF data-pabx-connected public/vite/assets/ControlDeskPage-B5t5tr6m.js && test -f public/vite/assets/dashboard-BnTnRDOh.js && test -f public/vite/assets/dashboard-By6_0Hy_.css && test -f app/services/pabx/brd_removal_checks.rb && test -f app/services/pabx/brd_input_types.rb && test -f app/services/jrc_contact_center/brd_suite.rb && test -f app/controllers/api/v1/accounts/jrc_contact_center/brd_operations_controller.rb && test -f config/brd/operations.json && grep -qF /brd_operations public/vite/assets/*.js && grep -qF BRD_SUITE public/vite/assets/*.js && test -f app/services/pabx/brd_directory.rb && test -f app/services/jrc_contact_center/pabx_queue_import.rb && grep -qF data-queue-batch public/vite/assets/ControlDeskPage-B5t5tr6m.js && grep -qF data-directory public/vite/assets/ControlDeskPage-B5t5tr6m.js && test -f app/services/jrc_contact_center/pabx_number_display.rb && grep -qF data-did-route public/vite/assets/ControlDeskPage-B5t5tr6m.js && grep -qF display_did public/vite/assets/*.js && grep -qF data-line-desk public/vite/assets/*.js && grep -qF data-create-remote public/vite/assets/*.js && grep -qF data-remote-table public/vite/assets/*.js && grep -qF data-remote-edit public/vite/assets/*.js && grep -qF data-show-local public/vite/assets/*.js && grep -qF data-link-edit public/vite/assets/*.js && grep -qF data-confirm-edit public/vite/assets/*.js && test -f app/services/jrc_contact_center/brd_operator_access.rb && test -f app/services/jrc_contact_center/brd_did_import.rb && test -f app/services/pabx/brd_operator_probe.rb && grep -qF data-operator-desk public/vite/assets/*.js && test -f app/services/jrc_contact_center/brd_operator_grant.rb && grep -qF operator_delegations app/services/jrc_contact_center/brd_operator_grant.rb && test -f app/services/jrc_contact_center/brd_operator_sessions.rb && test -f app/services/jrc_contact_center/brd_operator_session.rb && grep -qF operator_identities app/services/jrc_contact_center/brd_operator_grant.rb && grep -qF data-operator-login public/vite/assets/*.js && test ! -e script/brd_promote && test ! -e script/brd_image && test ! -e .env && cat .git_sha'
    assert run('docker','run','--rm','--network','none','--read-only','--entrypoint','sh',ref,'-ec',cmd)==SOURCE
    assert receipt==verify_remote(d)
    print('PULL_OK',json.dumps(dict(fresh_pull=True,assets_verified=True,**receipt)))

if __name__=='__main__':
    try:
        if not __debug__:raise RuntimeError()
        assert env['GITHUB_REPOSITORY_ID']=='1402004925' and env['GITHUB_REPOSITORY']=='ClaudioHideki/jrc-conversas-lab2'
        assert env['RUNNER_ENVIRONMENT']=='github-hosted' and env['GITHUB_REF_NAME']=='codex/brd-ghcr-85f0f47d7-52844696054'
        assert env['GITHUB_EVENT_NAME']=='push' and env['GITHUB_RUN_ATTEMPT']=='1' and env['SOURCE_SHA']==SOURCE
        {'push':promote,'pull':pull}[sys.argv[1]]()
    except Exception as exc:
        print('STOP',type(exc).__name__,getattr(exc,'code',None),[f.lineno for f in traceback.extract_tb(exc.__traceback__)])
        if isinstance(exc,subprocess.CalledProcessError):
            print('Docker',exc.args[0],(exc.stderr or b'').decode(errors='ignore').split('?')[0][:145])
        sys.exit(1)
