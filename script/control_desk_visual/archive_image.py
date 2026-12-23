"""Archive a successful preview only, into the approved unlisted draft. No registry writes."""
import hashlib, io, json, os, re, shutil, subprocess, sys, tarfile, urllib.parse, urllib.error, time
from pathlib import Path
from upload_private import api as request, denied, recover, API, REPO, RELEASE
import http.client
TRANSIENT=(urllib.error.URLError, TimeoutError, ConnectionError, http.client.IncompleteRead, json.JSONDecodeError)

class IncompletePart(Exception):
    pass

def retryable(error):
    return not isinstance(error,urllib.error.HTTPError) or error.code in (408, 429, 500, 502, 503, 504)

def read_back(function,*args):
    for attempt in range(4):
        try:
            return function(*args)
        except TRANSIENT as error:
            if not retryable(error) or attempt == 3:
                raise
            time.sleep(5 * (attempt + 1))

def api(url):
    return read_back(request,url)

def upload(d,name,data,kind):
    # Reconcile an ambiguous response against the very same restricted draft.
    # Never replace an asset. A stranded starter requires a separate part set.
    for attempt in range(4):
        try:
            return request(d["upload_url"].split("{")[0]+"?name="+name,data,kind)
        except TRANSIENT as error:
            if not retryable(error) and not (isinstance(error,urllib.error.HTTPError) and error.code==422):
                raise
        time.sleep(8 * (attempt + 1))
        d=draft()
        matches=[a for a in d["assets"] if a["name"]==name]
        assert len(matches)<=1
        if matches and matches[0]["state"]=="starter":
            time.sleep(15)
            d=draft()
            matches=[a for a in d["assets"] if a["name"]==name]
            assert len(matches)<=1
        if matches:
            if matches[0]["state"]=="starter" and ".tar.gz.part" in name:
                raise IncompletePart()
            return matches[0]
    raise RuntimeError("No verified upload")

CHUNK=96*1024**2
P=Path(os.environ["RUNNER_TEMP"])
RUN=os.environ["GITHUB_RUN_ID"]
SOURCE=os.environ["SOURCE_SHA"]
BRANCH="codex/control-desk-pabx-publicacao-20261223"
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
    denied(d["url"])
    d["assets"]=draft_assets()
    assert len(d["assets"])<1000
    return d

def put(suffix,data,kind="application/octet-stream"):
    d=draft()
    name=PREFIX+suffix
    assert re.fullmatch("[a-z0-9A-Z._-]+",name) and 0<len(data)<=CHUNK
    assert all(a["name"]!=name for a in d["assets"])
    asset=upload(d,name,data,kind)
    sha=digest(data)
    assert asset["state"]=="uploaded" and asset["size"]==len(data) and asset["name"]==name
    assert asset["digest"]=="sha256:"+sha and asset["url"]==API+"/releases/assets/"+str(asset["id"])
    assert asset["browser_download_url"].startswith("https://github.com/"+REPO+"/releases/download/")
    denied(asset["url"])
    denied(asset["browser_download_url"])
    recovered=read_back(recover,asset,len(data))
    assert digest(recovered)==sha and recovered==data
    return dict(name=name,bytes=len(data),sha256=sha,id=asset["id"]),recovered

def main():
    assert os.environ["GITHUB_REPOSITORY"]==REPO and os.environ["RUNNER_ENVIRONMENT"]=="github-hosted"
    assert os.environ["GITHUB_RUN_ATTEMPT"]=="1" and os.environ["GITHUB_EVENT_NAME"]=="workflow_dispatch"
    assert os.environ["GITHUB_SHA"]==os.environ["EXPECTED_INFRA_SHA"]
    assert os.environ["GITHUB_REF_NAME"]=="codex/control-desk-visual-image-ci-20261217"
    assert SOURCE=="19d51eedbde4fc5d5252de0745ce520c89ca6a69" and api(API+"/branches/"+BRANCH)["commit"]["sha"]==SOURCE
    assert api(API+"/branches/main")["commit"]["sha"]=="e372e2392fe6b936c7404b926df6b70689ac3b65"
    d=draft()
    assert len(d["assets"])+100<1000 and not any(a["name"].startswith(PREFIX) for a in d["assets"])
    if sys.argv[1]=="preflight":
        assert not ROOT.exists()
        print("Draft access and bounded storage capacity verified before construction")
        return
    assert sys.argv[1]=="save" and os.environ["TESTED"]=="success" and os.environ["ARCHIVED"]=="success"
    summary=json.loads((ROOT/"candidate-summary.json").read_bytes())
    assert summary["source_sha"]==SOURCE and summary["infrastructure_sha"]==os.environ["GITHUB_SHA"]
    assert summary["full_app_Chrome_cases"]==8 and summary["native_libraries_PDF_fonts_XLSX_OCR_Rails_Sidekiq_audio_and_UI_passed"] is True
    assert summary["administrator_cards"]==15 and summary["administrator_links"]==summary["new_admin_links"]==15 and summary["agent_cards"]==8
    assert summary["published"] is False and summary["registry_digest"] is None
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
    for series in ("",".set2",".set3"):
        if series:
            fresh=draft()
            assert len(fresh["assets"])+40<1000
            assert not any(a["name"].startswith(PREFIX+series) for a in fresh["assets"])
            alias=P/(PREFIX+series+".tar.gz")
            os.link(target,alias)
            target=alias
        try:
            whole=hashlib.sha256()
            restored=hashlib.sha256()
            parts=[]
            roundtrip=P/(PREFIX+series+".verified.tar.gz")
            with target.open("rb") as f, roundtrip.open("xb") as received:
                while data:=f.read(CHUNK):
                    whole.update(data)
                    piece,back=put(series+".tar.gz.part%03d"%(len(parts)+1),data)
                    parts.append(piece)
                    received.write(back)
                    restored.update(back)
                    del back
            break
        except IncompletePart:
            if series==".set3":
                raise
            print("A partial upload remains isolated. Rechecking under a fresh part set.",flush=True)
            time.sleep(15)
    assert all(item['name']==target.name+'.part%03d'%i for i,item in enumerate(parts,1))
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
    manifest=dict(repository=REPO,release_id=RELEASE,source_sha=SOURCE,infra_sha=os.environ["GITHUB_SHA"],run=int(RUN),
        platform="linux/amd64",tag=TAG,image_id=img["Id"],manifest_digest=summary["local_manifest_digest"],
        layers=len(img["RootFS"]["Layers"]),image_bytes=img["Size"],archive=target.name,archive_bytes=size,archive_sha256=whole.hexdigest(),
        parts=parts,smoke_passed=True,full_ui=8,private_recovery_verified=True,registry_push=False,
        archive_load_verified=True,original_passes=0,blocked_originals=5,independent_public_passes=5,
        prior_run=summary['prior_run'],retest_run=summary['retest_run'],
        administrator_cards=summary["administrator_cards"],administrator_links=summary["administrator_links"],agent_cards=summary["agent_cards"],new_admin_links=summary["new_admin_links"],
        native_run=summary["native_run"],browser_run=summary["browser_run"])
    raw=(json.dumps(manifest,indent=2)+"\n").encode()
    record,_=put(".manifest.json",raw,"application/json")
    checksums="".join(piece["sha256"]+"  "+piece["name"]+"\n" for piece in parts+[record])
    checksums+=whole.hexdigest()+"  "+target.name+"\n"
    hashes,_=put(".sha256",checksums.encode(),"text/plain")
    instructions=("# JRC Conversas para homologação isolada em Linux/amd64\n\n"
        "Mantenha a release em rascunho. Baixe somente os arquivos indicados no manifesto usando acesso autenticado de escrita. "
        "Verifique o SHA-256 de cada parte, concatene em ordem numérica e confirme o hash do arquivo completo antes de carregar a imagem.\n\n"
        "Em um diretório vazio com os arquivos desta execução, use bash com pipefail e execute os comandos em ordem.\n\n"
        "~~~bash\nset -euo pipefail\n"
        "echo '"+record["sha256"]+"  "+record["name"]+"' | sha256sum -c -\n"
        "echo '"+hashes["sha256"]+"  "+hashes["name"]+"' | sha256sum -c -\n"
        "head -n -1 "+hashes["name"]+" | sha256sum -c -\n"
        "cat "+" ".join(p["name"] for p in parts)+" > "+target.name+"\nsha256sum -c "+hashes["name"]+"\n"
        "docker image load -i "+target.name+"\n"
        "docker image inspect --format '{{.Id}} {{.Os}}/{{.Architecture}} {{index .Config.Labels \"org.opencontainers.image.revision\"}}' "+TAG+"\n~~~\n\n"
        "Confira "+img["Id"]+" linux/amd64 "+SOURCE+". Use somente PostgreSQL e Redis descartáveis e dados sintéticos. "
        "A etiqueta é local. Não faça push, deploy ou conexão com serviços de produção.\n")
    guide,_=put(".recovery.md",instructions.encode(),"text/markdown")
    final=draft()
    for piece in parts+[record,hashes,guide]:
        assert any(a["id"]==piece["id"] and a["digest"]=="sha256:"+piece["sha256"] and a["size"]==piece["bytes"] for a in final["assets"])
    print(json.dumps(dict(verified_draft=RELEASE,manifest=record,hashes=hashes,guide=guide,archive_sha256=whole.hexdigest(),
        image_id=img["Id"],manifest_digest=manifest["manifest_digest"],image_bytes=img["Size"],archive_bytes=size,part_count=len(parts))))

if __name__=="__main__":
    try: main()
    except Exception as e:
        import traceback
        print("Restricted export stopped",type(e).__name__,[line.lineno for line in traceback.extract_tb(e.__traceback__) if line.filename==__file__])
        sys.exit(1)
