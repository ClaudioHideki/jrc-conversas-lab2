"""Run unmodified restricted originals; audit blocked evidence separately from public service assertions."""
import hashlib, json, os, subprocess, sys, traceback
from pathlib import Path
E=os.environ
W=Path(E["GITHUB_WORKSPACE"])
P=W/"product"
I=W/"infrastructure"
O=Path(E["RUNNER_TEMP"])/"cc-visual-native"
S="68aeb59c591d54203742488e97d2d1743f5e2d46"
F=[["spec/requests/api/v1/accounts/jrc_contact_center/queue_audio_binding_concurrency_spec.rb","a57f8574e7d8d4d01470ed4a47e259a1c71082be"],["spec/services/jrc_contact_center/synthetic_recording_customer_records_seed_spec.rb","1c3c90e82f9c7421c41958c9c0f689b813103c80"],["script/jrc_call_center_recording_customer_records_seed.rb","8aeaa4ced589f2f9f4fa1231ff26b178dc404723"]]
DB='jrc_sd_bc_portal_concurrency_20261025_test'

def git(folder,*args):
    return subprocess.check_output(["git",*args],cwd=folder,text=True).strip()

def validate():
    assert E['GITHUB_REPOSITORY']=='ClaudioHideki/jrc-conversas-lab2' and E['GITHUB_REPOSITORY_ID']=='1402004925'
    assert E["GITHUB_REF_NAME"]=="codex/control-desk-visual-five-ci-20261218" and E['GITHUB_RUN_ATTEMPT']=='1'
    assert E['RUNNER_ENVIRONMENT']=='github-hosted' and E['GITHUB_EVENT_NAME']=='workflow_dispatch'
    assert E['GITHUB_SHA']==E['EXPECTED_INFRA_SHA']==git(I,'rev-parse','HEAD')
    assert E['PRODUCT_SHA']==E['SOURCE_SHA']==S==git(P,'rev-parse','HEAD')
    assert not git(P,'status','--porcelain') and not git(I,'status','--porcelain')
    for path,blob in F:
        assert git(P,'rev-parse','HEAD:'+path)==git(P,'hash-object',path)==blob
    assert E['POSTGRES_HOST']=='127.0.0.1' and E['POSTGRES_DATABASE']==DB and E['REDIS_URL']=='redis://127.0.0.1:6379/15'
    assert E['RAILS_ENV']=='test' and not any(E.get(k) for k in ('GH_TOKEN','GITHUB_TOKEN','DATABASE_URL','SUPABASE_URL','SUPABASE_SERVICE_ROLE_KEY','RAILS_MASTER_KEY'))
    assert O.is_dir() and not O.is_symlink()

def write(n,d):
    (O/(n+'.json')).write_text(json.dumps(d,sort_keys=True,indent=2))

def run(n,args,code=0,schema=None):
    env=dict(E,SCHEMA=str(schema or O/'disposable-schema.rb'),BUNDLE_GEMFILE=str(P/'Gemfile'))
    with (O/(n+'.log')).open('w') as out:
        result=subprocess.run(args,cwd=P,stdout=out,stderr=subprocess.STDOUT,env=env,timeout=900)
    write(n+'-exit',dict(exit=result.returncode))
    assert result.returncode==code,n

def rspec(n,paths,code):
    loc=O/(n+'.json')
    run(n,['bundle','exec','rspec',*paths,'--format','json','--out',str(loc)],code)
    d=json.loads(loc.read_text())
    summary=d['summary']
    assert summary['example_count']==len(d['examples'])==len({r["id"] for r in d['examples']})==5
    assert summary['pending_count']==summary['errors_outside_of_examples_count']==0
    assert summary['failure_count']==(5 if code else 0)
    return d['examples']

def main():
    validate()
    run("init",["bundle","exec","rails","db:create","db:schema:load"],schema=P/"db/schema.rb")
    run("idempotent",["bundle","exec","rails","db:migrate"])
    run("capacity",["node","--input-type=module","-e",'import {sampleResources,resourceReason} from "./script/jrc_vite_build.mjs"; const s=sampleResources(process.cwd()); console.log(JSON.stringify(s)); if(resourceReason(s,true))process.exit(1)'])
    mem=json.loads((O/'capacity.log').read_text())['availableMemory']
    assert mem>=8*1024**3
    originals=rspec("restricted-originals",[F[0][0],F[1][0]],1)
    digest=hashlib.sha256('\n'.join(sorted(r['id'] for r in originals)).encode()).hexdigest()
    assert digest=="ada260f4ab0e237c89581b32257757847bb0e002ae4c6614b6ba577cf5fa05a3"
    reasons=[]
    for row in originals:
        a=row["file_path"].removeprefix("./")
        assert a in (F[0][0],F[1][0]) and row["status"]=="failed"
        x=row["exception"]
        if a==F[0][0]:
            assert x["class"]=="RuntimeError" and x["message"].strip()=="Exclusive committed queue audio database required"
            assert any(a+":25:" in l for l in x["backtrace"])
            reasons.append("restricted_repository")
        else:
            assert 'Owned recording customer context runner required' in x['message']
            assert x['class'] in ('RuntimeError','RSpec::Expectations::ExpectationNotMetError')
            assert x['message'].strip()=='Owned recording customer context runner required' or 'Exact owned recording customer context identities required' in x['message']
            reasons.append('restricted_branch')
    assert reasons.count('restricted_repository')==2 and reasons.count('restricted_branch')==3
    write("restricted-status",dict(product=S,infra=E['GITHUB_SHA'],original_ids=digest,blocked=5,passed=0,
          restricted_branch=3,restricted_repository=2,unchanged=True,original_exit=1))
    validate()
    print("Original restrictions enforced. Five blocked, zero original passes.",flush=True)
    service=rspec("public-service",[str(I/'script/control_desk_visual/lab2_independent_spec.rb')],0)
    assert all(r['status']=='passed' and not r.get('exception') for r in service)
    validate()
    write("isolated-summary",dict(source_sha=S,infrastructure_sha=E['GITHUB_SHA'],blocked_originals=5,
          original_passes=0,independent_public_passes=5,synthetic_only=True,available_memory=mem,
          no_private_identity=True,external_provider_homologation=False))
    print("Five separate public tests passed. Original restrictions remain unchanged.")

if __name__=='__main__':
    try: main()
    except Exception as error:
        write('failure-isolated',dict(exception=type(error).__name__,lines=[f.lineno for f in traceback.extract_tb(error.__traceback__) if f.filename==__file__]))
        print('Check stopped. Inspect restricted diagnostic.')
        sys.exit(1)
