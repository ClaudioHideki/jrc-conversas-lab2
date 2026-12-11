"""Focused native frontend rules. A formatter suggestion is never a passing product."""
import hashlib,json,os,subprocess,sys
from pathlib import Path

ROOT=Path(os.environ['JRC_QA_PRODUCT']).resolve()
INFRA=Path(os.environ['JRC_QA_INFRASTRUCTURE']).resolve()
MANIFEST=json.loads((INFRA/'script/cc_synthesis_frontend_qa/manifest.json').read_text())
PREFIX=Path('/tmp/cc-synthesis-ui')
def git(*args):
    return subprocess.check_output(['git',*args],cwd=ROOT,text=True).strip()
def write(name,value):
    Path(str(PREFIX)+'-'+name+'.json').write_text(json.dumps(value,indent=2)+'\n')
def identity():
    assert os.environ['RUNNER_ENVIRONMENT']=='github-hosted'
    assert os.environ['GITHUB_REPOSITORY']=='ClaudioHideki/jrc-conversas-lab2'
    assert os.environ['GITHUB_REPOSITORY_ID']=='1402004925'
    assert os.environ['GITHUB_EVENT_NAME']=='workflow_dispatch' and os.environ['GITHUB_RUN_ATTEMPT']=='1'
    assert os.environ['INFRASTRUCTURE_BRANCH']==MANIFEST['infrastructure_branch']
    assert os.environ['INFRASTRUCTURE_SHA']==os.environ['EXPECTED_INFRASTRUCTURE_SHA']
    assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=INFRA,text=True).strip()==os.environ['INFRASTRUCTURE_SHA']
    assert git('rev-parse','HEAD')==os.environ['PRODUCT_SHA']==MANIFEST['product_sha']
    assert git('rev-parse','HEAD^{tree}')==MANIFEST['product_tree']
    assert not git('status','--porcelain')
    changed=set(git('diff','--name-only',MANIFEST['base_product_sha'],'HEAD').splitlines())
    assert changed==set(MANIFEST['changed_paths']) and len(changed)==52
    assert not git('diff','--name-only','--diff-filter=D',MANIFEST['base_product_sha'],'HEAD')
    for relative,row in MANIFEST['files'].items():
        path=(ROOT/relative).resolve()
        assert path.is_relative_to(ROOT) and not (ROOT/relative).is_symlink()
        assert hashlib.sha256(path.read_bytes()).hexdigest()==row['candidate_sha256'],relative
    proof={'product_sha':MANIFEST['product_sha'],'product_tree':MANIFEST['product_tree'],
           'infrastructure_sha':os.environ['INFRASTRUCTURE_SHA'],'source_files':len(MANIFEST['files']),
           'changed_paths':sorted(changed),'files':MANIFEST['files'],'no_overlay_applied':True,
           'native_reexecuted':False,'Chrome_reexecuted':False,'whole_product_accepted':False}
    write('identity',proof)
def lint():
    files=MANIFEST['frontend_lint_paths']
    assert len(files)==len(set(files))==10
    run=subprocess.run(['pnpm','exec','eslint','--format','json',*files],cwd=ROOT,capture_output=True,text=True)
    assert run.returncode in (0,1),run.stderr[-4000:]
    rows=json.loads(run.stdout)
    assert len(rows)==len(files)
    names={Path(row['filePath']).resolve().relative_to(ROOT).as_posix() for row in rows}
    assert names==set(files)
    write('eslint',rows)
    if run.returncode or any(row['errorCount'] or row['fatalErrorCount'] or row['warningCount'] for row in rows):
        suggestion=subprocess.run(['pnpm','exec','eslint','--fix-dry-run','--format','json',*files],
                                  cwd=ROOT,capture_output=True,text=True)
        assert suggestion.returncode in (0,1),suggestion.stderr[-4000:]
        proposed=json.loads(suggestion.stdout)
        write('format-review',{'diagnostic_only':True,'product_sha':MANIFEST['product_sha'],
                              'original_sha256':{p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in files},
                              'results':proposed,'whole_product_accepted':False})
        raise AssertionError('Actual product lint failed; dry-run suggestions require review and a new checkpoint')
    print('Focused existing ESLint rules: 10 files, zero errors and zero warnings')
def vue():
    files=MANIFEST['vue_specs']
    result=subprocess.run(['pnpm','exec','vitest','run',*files,'--maxWorkers=1','--minWorkers=1',
                           '--no-file-parallelism','--reporter=default','--reporter=json',
                           '--outputFile=/tmp/cc-synthesis-ui-vitest.json'],cwd=ROOT)
    assert result.returncode==0,'Native Vue execution failed; preserve actual JSON'
    report=json.loads(Path('/tmp/cc-synthesis-ui-vitest.json').read_text())
    assert report['numTotalTests']==report['numPassedTests']==sum(files.values())==71
    assert report['numFailedTests']==report['numPendingTests']==0
    actual={Path(row['name']).resolve().relative_to(ROOT).as_posix():len(row['assertionResults']) for row in report['testResults']}
    assert actual==files and len(actual)==len(report['testResults'])==3
    assert all(row['status']=='passed' and row['assertionResults'] for row in report['testResults'])
    cases=[case for row in report['testResults'] for case in row['assertionResults']]
    assert len(cases)==71 and all(case['status']=='passed' and not case.get('failureMessages') for case in cases)
    assert not report.get('unhandledErrors',[]) and report.get('success') is True
    identity()
    write('verified',{'product_sha':MANIFEST['product_sha'],'infrastructure_sha':os.environ['INFRASTRUCTURE_SHA'],
                         'examples':71,'files':actual,'failures':0,'pending':0,'native_reexecuted':False,
                         'Chrome_reexecuted':False,'whole_product_accepted':False})
if __name__=='__main__':
    identity()
    if sys.argv[1]=='checks':
        os.chdir(ROOT)
        for script in ['script/jrc_call_center_workflow_check.py','script/jrc_call_center_workflow_check_test.py',
                       'script/cc_image_preparation/verify_native_evidence_test.py',
                       'script/jrc_call_center_traceability_test.py','script/jrc_call_center_traceability.py']:
            args=['python3','-B',script]
            if script.endswith('/jrc_call_center_workflow_check.py'):args.append('.github/workflows/call-center-administration.yml')
            subprocess.run(args,check=True)
    elif sys.argv[1]=='frontend':
        lint()
        vue()
    else:raise AssertionError('Unknown validation mode')
