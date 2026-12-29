"""Check the restricted release and pin this promotion to the approved source."""
import hashlib, io, json, os, re, shutil, subprocess, sys, tarfile, urllib.parse, urllib.error, time
from pathlib import Path
from draft_api import api, denied, recover, API, REPO, RELEASE

CHUNK=256*1024**2
P=Path(os.environ["RUNNER_TEMP"])
RUN=os.environ["GITHUB_RUN_ID"]
SOURCE=os.environ["SOURCE_SHA"]
BRANCH="codex/brd-hml-cd92dce78"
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

def gate():
    assert os.environ['GITHUB_REPOSITORY']==REPO and os.environ['RUNNER_ENVIRONMENT']=='github-hosted'
    assert os.environ['GITHUB_REF_NAME'] == 'codex/brd-ghcr-cd92dce78-52517752758'
    assert SOURCE=='cd92dce7858d4466adc2df87573155e1a025ca5a' and os.environ['IMAGE']==TAG
    assert api(API+'/branches/codex/brd-ghcr-cd92dce78-52517752758')['commit']['sha']==os.environ['GITHUB_SHA']
    assert api(API+'/branches/main')['commit']['sha']=='8a7ef0447249b83e42f4047aeb838e361e3b70d8'
    assert api(API+'/commits/'+SOURCE)['commit']['tree']['sha']=='80fd74980975159db97b38b62d68576b7d307c1d'
    assert api(API+'/commits/'+SOURCE)['parents'][0]['sha']=='5107ba912e63aa17a54cd9ebb647c0df250c7d9d'
    return draft()
