"""Run unmodified restricted originals; audit blocked evidence separately from public service assertions."""
import hashlib, json, os, subprocess, sys, traceback
from pathlib import Path
E=os.environ
W=Path(E["GITHUB_WORKSPACE"])
P=W/"product"
I=W/"infrastructure"
O=Path(E["RUNNER_TEMP"])/"cc-visual-native"
S="4dc74ffbbf498455847a36164cd2a6aa1bf333f5"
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
    base="5dea05d1962b5e4d0af927c519d014229a95a410"
    subprocess.run(["git","merge-base","--is-ancestor",base,S],cwd=P,check=True)
    files={'ROADMAP.md': '177abbde493f3d416653bb554dd9bca53d86ae6c164979cf8e2d00c26f2f4c10', 'TASKS.md': 'e80983d51ab50852f4bd6fa86bf245f1665585a876d62fddf841f261f24339c7', 'app/controllers/api/v1/accounts/base_controller.rb': 'f75b1b1df9045a2e2c05a64f48eed52be77bccbd1d752cf85030e19c9d4941f7', 'app/controllers/api/v1/accounts/jrc_contact_center/access_authorizations_controller.rb': 'c2ef0338c979c82d0b8f05ea6d52a48dddaffc84bb9bfcc017a90068442e2e9c', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb': '67fecb598b63c4006f42da2e9b9284151e0b65335e9b823cbff71b27e4d223a9', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue': '2bd93741113aad91a90a4eaed108f335cda88557ff9015806ea8294353cf56b4', 'app/javascript/dashboard/helper/agentModuleAccess.js': 'ead5b8009bd5c6c4d1bf5950701a8785f9073f3376de4a95b14863bf222ffb1f', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': '222f85a3e2cea25c800afe384e8d202254db464430fd6d7027622e71df7d8314', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js': '15d042f6ba386cff6987761c9804c8c47ee47c2a4bab5a514a26853dcd66f16b', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue': '7633c2e4826b313c510b8aee38df3fec42a1664398366e43fbd77469871ea898', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue': 'c5d6db8c336878edbda006335449447e37559e0cd489bea9dfeef009586e7d94', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.spec.js': '31fa032d64948a6b7c70d6ba75a1a0d2f113f657f97c564c34e9e6b2a52b50d7', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue': '1c9484ff3f3b23e5b7da28335eb6036ed2a10f6222f04cfd9ac3cdde4e045048', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRolePermissions.vue': 'f82df805a56c1ac814a32ec687078a2be5fd860651082d653071acf2bbafb06e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue': 'ed8dbc07634e082d1ce6b39d9a73e8a6ea0b29bfaa1e7092b7333f12f8fb4e6b', 'app/javascript/dashboard/routes/index.js': '98c9ed05514291e0f49da5c003b8053bd0561bae4ca7a52a5264bd1f791a8045', 'app/models/account_user.rb': 'ca0b783b11dd44e5954e01b6fcae2389488dae0bc0768223e13ef6d09b78de07', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb': 'aeaa3c23b73a04a3ec262480c0036c7c64da7a3837107bbd8c850fabfa11c127', 'app/policies/contact_policy.rb': 'b8c0b135b9094536160b82125b216e7c147aac6855b04278bf2994f1934fa53e', 'app/policies/jrc_contact_center/module_policy.rb': '2fd3d7a33fdc11ce3c965d917c12e944a4bbb394aaa50f7cdec13b2f8a081fcf', 'app/policies/jrc_customers/directory_policy.rb': '4f59cfaffb848101ee373424d60c5dd5d264bbd58477d1d32573709d0484facd', 'app/policies/jrc_relationship/module_policy.rb': 'bdb9aada00bf29971681c2f41a0f53a49c34c3e5ef8dd2f8047c6646c0614f2e', 'app/services/conversations/inbox_visibility.rb': '57d91830dfa9f56802e00394e7268d102e781ad7e18a7dc63d0df014829c62df', 'app/services/jrc_approvals/authorization.rb': 'aec899a862338862f272a4e576f30935360129fff6882a5e7ed82d36ce79aa98', 'app/services/jrc_contact_center/access_authorization.rb': '8472ec2d99cb6f99f1faafe66ed23855ca58115e6a5b2a29b18c4715ce030fd7', 'app/services/jrc_contact_center/administration.rb': '0fd250c8fe1eb21f99eefe08352cddc2a5fcb6c349e7499e075af5c16792c9c8', 'app/services/jrc_contact_center/desk_directory.rb': '69f579b80c8acc75951c1fd36a302759c184c7830a135972b997ae6c90e0e79a', 'app/services/jrc_contact_center/ivr_draft_access.rb': '2bd2e9ac8d205a17bab92e28dbbb365d8c3929f041bfbb4cacb0481397b9f1d5', 'app/services/jrc_contact_center/module_access.rb': 'ed70d16465cff03346682e9e0179786fa330d15f020b4fa909aa62f6beae7508', 'app/services/jrc_operations/access.rb': 'c6f5d454aab2855a20b27a830fe1b37c676953ca2937b7720659ec87d3202c2f', 'app/services/jrc_operator/access.rb': 'e9ac348687da73d38a72e74ab94c9f38a7061f5400175bf8deac47875108b82e', 'app/services/jrc_projects/authorization.rb': 'b5bbb4dffe24b40bc09483b100df61724345edea0479b068e2361c872d67d52a', 'app/services/jrc_service_desk/operational_context.rb': '4a0383ae50a1519fcec67be378a688def1c56c3b863de71435c864ee0fb1e3d9', 'app/services/pabx/access.rb': 'f29e506c9970ca3ce9ff824910c55a5a1dc8796653cdcd1617d32246b06f6a30', 'app/services/search_service.rb': '4d9d56fa28e2a504e36a689bd607fef9e0e852ce07244c7eea8a6288db8b247f', 'app/views/api/v1/models/_user.json.jbuilder': 'd42ee4fffe85649469d2ed5cf257b081e53ccbf6846682614dac91db7b157778', 'db/migrate/20261219090000_add_jrc_module_limits_to_account_users.rb': 'a8a86cd2f12c72134801d48594392ac135b60a28627cda66b036f3dad32b6493', 'db/schema.rb': '3498580417f8f87ecdf16af5e498558ea4f4e970ad5031674131ded1f4b28c00', 'docs/adr/20261219-control-desk-consulta-administrativa.md': 'ea68191af3b7da3312d7e3a1ed356898896e2122d7ac77d21c6ab1b5966d442c', 'docs/adr/20261219-control-desk-matriz-de-acesso.md': '01053eab73005489a8b8fb598711b1d192c5a949e6259de4ba1f42680c66944a', 'spec/requests/api/v1/accounts/jrc_contact_center/agent_module_access_spec.rb': '58e242949289ef926ce695eb2cab75c08ca808b88e7f0f4343b838bac58d1462', 'spec/requests/api/v1/accounts/jrc_contact_center/desk_read_spec.rb': 'b3478b453c9c9347dcad75f358a74e6c00f364dd30698dc27e7232ee6ad5c9a6'}
    assert git(P,"diff","--no-renames","--name-only",base,S).splitlines()==sorted(files)
    assert all(hashlib.sha256((P/path).read_bytes()).hexdigest()==digest for path,digest in files.items())
    original=W/"prior-schema.rb"
    original.write_bytes(subprocess.check_output(["git","show",base+":db/schema.rb"],cwd=P))
    run("previous",["bundle","exec","rails","db:create","db:schema:load"],schema=original)
    before=W/"schema-before.rb"
    run("prior-structure",["bundle","exec","rails","db:schema:dump"],schema=before)
    upgraded=W/"upgraded-schema.rb"
    run("upgrade",["bundle","exec","rails","db:migrate","db:schema:dump"],schema=upgraded)
    def delta(source):
        import re
        changed,n=re.subn(rb"define\(version: [0-9_]+\)", b"define(version: 2026_12_19_090000)", source)
        assert n==1 and b'jrc_module_limits' not in source
        anchor=b'    t.jsonb "jrc_projects_permissions", default: {{}}, null: false'
        assert changed.count(anchor)==1
        return changed.replace(anchor,anchor+b'\n    t.jsonb "jrc_module_limits", default: {{}}, null: false')
    expected=delta(before.read_bytes())
    code=(P/"db/schema.rb").read_bytes()
    assert delta(original.read_bytes())==code
    if expected!=upgraded.read_bytes():
        import difflib
        (O/"schema-change.log").write_text("".join(difflib.unified_diff(expected.decode().splitlines(True),upgraded.read_text().splitlines(True),n=1)))
    run("init",["bundle","exec","rails","db:create","db:schema:load"],schema=P/"db/schema.rb")
    run("idempotent",["bundle","exec","rails","db:migrate"])
    run("capacity",["node","--input-type=module","-e",'import {sampleResources,resourceReason} from "./script/jrc_vite_build.mjs"; const s=sampleResources(process.cwd()); console.log(JSON.stringify(s)); if(resourceReason(s,true))process.exit(1)'])
    mem=json.loads((O/'capacity.log').read_text())['availableMemory']
    assert mem>=8*1024**3
    clean=W/"fresh-schema.rb"
    run("fresh-structure",["bundle","exec","rails","db:schema:dump"],schema=clean)
    write("upgrade-check",dict(prior=base,source=S,expected=files["db/schema.rb"],actual=hashlib.sha256(code).hexdigest(),upgraded=hashlib.sha256(upgraded.read_bytes()).hexdigest(),fresh=hashlib.sha256(clean.read_bytes()).hexdigest(),match=upgraded.read_bytes()==clean.read_bytes()==expected))
    specs=["spec/requests/api/v1/accounts/jrc_contact_center/"+name+"_spec.rb" for name in ("agent_module_access","desk_read","access_authorizations","administration_security","recordings","access_scope")]
    run("figure11",["bundle","exec","rspec",*specs,"--format","json","--out",str(O/"figure11.json")],code=0)
    proof=json.loads((O/"figure11.json").read_bytes())
    result=proof["summary"]
    assert result["pending_count"]==result["errors_outside_of_examples_count"]==result["failure_count"]==0
    assert result["example_count"]==len(proof["examples"])>=10
    assert {r["file_path"].removeprefix("./") for r in proof["examples"]}==set(specs)
    assert all(r["status"]=="passed" for r in proof["examples"])
    assert json.loads((O/"upgrade-check.json").read_bytes())["match"]
    validate()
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
