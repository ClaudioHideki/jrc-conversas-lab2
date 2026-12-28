"""Archive a successful preview only, into the approved unlisted draft. No registry writes."""
import hashlib, io, json, os, re, shutil, subprocess, sys, tarfile, urllib.parse, urllib.error, time
from pathlib import Path
from draft_api import api, denied, recover, API, REPO, RELEASE

CHUNK=256*1024**2
P=Path(os.environ["RUNNER_TEMP"])
RUN=os.environ["GITHUB_RUN_ID"]
SOURCE=os.environ["SOURCE_SHA"]
BRANCH="codex/brd-hml-bb55b8b17"
ROOT=P/("jrc-cc-image-"+RUN+"-1")
PREFIX="jrc-conversas-amd64-"+SOURCE[:12]+"-"+RUN
TAG="ghcr.io/claudiohideki/jrc-conversas-lab2:sha-"+SOURCE
DRAFT_TAG="control-desk-visual-storage-20261217-50139356019"


def draft_assets():
    items=[]
    for page in range(1,11):
        batch=api(API+"/releases/"+str(RELEASE)+"/assets?per_page=100&page="+str(page))
        assert type(batch) is list and len(batch)<=100
        items.extend(batch)
        if len(batch)<100:
            assert len(items)==len(set(row["id"] for row in items))
            return items
    raise RuntimeError("Release capacity reached")

def digest(data):
    return hashlib.sha256(data).hexdigest()

def draft():
    d=api(API+"/releases/"+str(RELEASE))
    assert d["id"]==486916125 and d["tag_name"]==DRAFT_TAG and d["draft"] is True
    assert d["published_at"] is None and d["url"]==API+"/releases/"+str(RELEASE)
    assert d["upload_url"].split("{")[0]=="https://uploads.github.com/repos/"+REPO+"/releases/"+str(RELEASE)+"/assets"
    if not getattr(draft, "checked", False):
        denied(d["url"])
        draft.checked=True
    d["assets"]=draft_assets()
    assert len(d["assets"])<1000
    return d

def put(suffix,data,kind="application/octet-stream"):
    d=draft()
    name=PREFIX+suffix
    assert re.fullmatch("[a-z0-9A-Z._-]+",name) and 0<len(data)<=CHUNK
    assert all(a["name"]!=name for a in d["assets"])
    asset=api(d["upload_url"].split("{")[0]+"?name="+name,data,kind)
    sha=digest(data)
    assert asset["state"]=="uploaded" and asset["size"]==len(data) and asset["name"]==name
    assert asset["digest"]=="sha256:"+sha and asset["url"]==API+"/releases/assets/"+str(asset["id"])
    assert asset["browser_download_url"].startswith("https://github.com/"+REPO+"/releases/download/")
    denied(asset["url"])
    denied(asset["browser_download_url"])
    recovered=recover(asset,len(data))
    assert digest(recovered)==sha and recovered==data
    return dict(name=name,bytes=len(data),sha256=sha,id=asset["id"]),recovered

def gate():
    assert os.environ['GITHUB_REPOSITORY']==REPO and os.environ['RUNNER_ENVIRONMENT']=='github-hosted'
    assert os.environ['GITHUB_REF_NAME']==BRANCH and os.environ['GITHUB_EVENT_NAME']=='push'
    assert SOURCE=='8efbec46591fc61ab6523c0afbce389d4c03dd92' and os.environ['IMAGE']==TAG
    assert api(API+'/branches/'+BRANCH)['commit']['sha']==os.environ['GITHUB_SHA']
    assert api(API+'/branches/main')['commit']['sha']=='8a7ef0447249b83e42f4047aeb838e361e3b70d8'
    check=api(API+'/actions/runs/52401008555')
    assert check['head_branch']==BRANCH and check['event']=='push'
    assert check['conclusion']=='success' and check['head_sha']=='9dd7916394e017e2085f2485e6c2e846bb47968b'
    assert api(API+'/commits/'+check['head_sha'])['parents'][0]['sha']==SOURCE
    assert api(API+'/commits/'+SOURCE)['commit']['tree']['sha']=='99161e75a0002877a429f7e907280c80f01df621'
    return draft()

def main():
    assert os.environ['GITHUB_EVENT_NAME']=='push' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
    d=gate()
    assert len(d['assets'])+42<1000 and not any(a['name'].startswith(PREFIX) for a in d['assets'])
    if sys.argv[1]=='preflight':
        print('PRODUCT',BRANCH,SOURCE,'CI 52401008555 success; draft access checked')
        return
    assert sys.argv[1]=='save'
    meta=json.loads((P/'metadata.json').read_bytes())
    manifest_digest=meta['containerimage.digest']
    assert re.fullmatch(r'sha256:[0-9a-f]{64}',manifest_digest)
    expected=(P/'image-id.txt').read_text().strip()
    summary={'image_config_digest':expected}
    env=os.environ.copy()
    env.pop("GH_TOKEN",None)
    img=json.loads(subprocess.check_output(["docker","image","inspect",TAG],env=env))[0]
    assert img["Id"]==summary["image_config_digest"] and img["Architecture"]=="amd64" and img["Os"]=="linux"
    assert img["Config"]["Labels"]["org.opencontainers.image.revision"]==SOURCE
    assert shutil.disk_usage(P).free > 2*img["Size"]+3*1024**3
    target=P/(PREFIX+".tar.gz")
    with target.open('xb') as f:
        save=subprocess.Popen(["docker","image","save",TAG],stdout=subprocess.PIPE,env=env)
        compress=subprocess.Popen(["gzip","-n","-3","-c"],stdin=save.stdout,stdout=f,env=env)
        save.stdout.close()
        assert compress.wait(timeout=1200)==0 and save.wait(timeout=120)==0
    size=target.stat().st_size
    assert 0<size<=32*CHUNK and len(d["assets"])+((size+CHUNK-1)//CHUNK)+3<1000
    with tarfile.open(target,"r:gz") as tar:
        entries=json.load(tar.extractfile("manifest.json"))
        assert len(entries)==1 and entries[0]["RepoTags"]==[TAG]
        config=tar.extractfile(entries[0]["Config"]).read()
        assert "sha256:"+digest(config)==img["Id"]
        assert len(entries[0]["Layers"])==len(json.loads(config)["rootfs"]["diff_ids"])
        assert all(tar.getmember(item).isfile() for item in entries[0]["Layers"])
    whole=hashlib.sha256()
    restored=hashlib.sha256()
    parts=[]
    roundtrip=P/(PREFIX+".verified.tar.gz")
    with target.open("rb") as f, roundtrip.open("xb") as received:
        while data:=f.read(CHUNK):
            whole.update(data)
            piece,back=put(".tar.gz.part%03d"%(len(parts)+1),data)
            parts.append(piece)
            received.write(back)
            restored.update(back)
            del back
    assert restored.hexdigest()==whole.hexdigest() and sum(p["bytes"] for p in parts)==size
    assert roundtrip.stat().st_size==size
    with roundtrip.open('rb') as received:
        assert hashlib.file_digest(received,'sha256').hexdigest()==whole.hexdigest()
    assert shutil.disk_usage(P).free > img["Size"]+3*1024**3
    subprocess.run(["gzip","-t",str(roundtrip)],check=True,timeout=600,env=env)
    subprocess.run(["docker","image","load","--input",str(roundtrip)],check=True,timeout=1200,env=env,stdout=subprocess.DEVNULL)
    check=json.loads(subprocess.check_output(["docker","image","inspect",TAG],env=env))[0]
    assert check['Id']==img['Id'] and check['RootFS']==img['RootFS'] and check['Size']==img['Size']
    assert check['Config']['Labels']['org.opencontainers.image.revision']==SOURCE
    assert check['Architecture']=='amd64' and check['Os']=='linux'
    manifest=dict(repository=REPO,release_id=RELEASE,source_sha=SOURCE,infra_sha=os.environ['GITHUB_SHA'],run=int(RUN),
        platform='linux/amd64',tag=TAG,image_id=img['Id'],manifest_digest=manifest_digest,source_branch=BRANCH,source_tree='99161e75a0002877a429f7e907280c80f01df621',
        layers=len(img['RootFS']['Layers']),diff_ids=img['RootFS']['Layers'],image_bytes=img['Size'],archive=target.name,
        archive_bytes=size,archive_sha256=whole.hexdigest(),parts=parts,private_recovery_verified=True,registry_push=False,
        archive_load_verified=True,source_validation=52401008555,validation='requires independent image QA')
    raw=(json.dumps(manifest,indent=2)+'\n').encode()
    record,_=put('.manifest.json',raw,'application/json')
    checksums=''.join(piece['sha256']+'  '+piece['name']+'\n' for piece in parts+[record])
    checksums+=whole.hexdigest()+'  '+target.name+'\n'
    hashes,_=put('.sha256',checksums.encode(),'text/plain')
    print('CANDIDATE',json.dumps({k:v for k,v in manifest.items() if k not in ('parts','diff_ids')}))
    print('PRIVATE_MANIFEST',record['id'],record['sha256'],'PARTS',len(parts))
    with open(os.environ['GITHUB_STEP_SUMMARY'],'a') as f:
        for k in ('source_sha','source_tree','manifest_digest','image_id','archive_sha256','archive_bytes','platform','registry_push'):
            print('- '+k+' `'+str(manifest[k])+'`',file=f)
        print('- Protected draft',RELEASE,'manifest',record['id'],record['sha256'],'parts',len(parts),file=f)
if __name__=='__main__': main()
