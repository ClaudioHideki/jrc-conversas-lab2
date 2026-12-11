"""Safe style suggestions in a separate runner worktree; never a product overlay or approval."""
import hashlib,json,os,subprocess
from pathlib import Path

root=Path(os.environ["JRC_QA_PRODUCT"]).resolve()
review=Path(os.environ["RUNNER_TEMP"])/"synthesis-style-review"
assert os.environ["RUNNER_ENVIRONMENT"]=="github-hosted" and not review.exists()
rows=json.loads(Path("/tmp/cc-synthesis-rubocop.json").read_text())
paths=[row["path"] for row in rows if any(offense["correctable"] for offense in row["new_offenses"])]
assert paths and all(path.endswith(".rb") and not path.startswith("/") and ".." not in Path(path).parts for path in paths)
subprocess.run(["git","worktree","add","--detach",str(review),os.environ["PRODUCT_SHA"]],cwd=root,check=True)
environment={**os.environ,"BUNDLE_GEMFILE":str(root/"Gemfile")}
rules="Layout,Naming/BlockForwarding,Naming/RescuedExceptionsVariableName,Style/ArgumentsForwarding,Style/IfUnlessModifier,Performance/RedundantBlockCall"
result=subprocess.run(["bundle","exec","rubocop","-a","--only",rules,"--format","json",*paths],
                      cwd=review,env=environment,capture_output=True,text=True)
assert result.returncode in (0,1),result.stderr
Path("/tmp/cc-synthesis-style-rubocop.json").write_text(result.stdout)
changed=subprocess.check_output(["git","diff","--name-only"],cwd=review,text=True).splitlines()
assert changed and set(changed).issubset(paths)
subprocess.run(["git","diff","--check"],cwd=review,check=True)
sources={}
for path in changed:
    subprocess.run(["ruby","-c",path],cwd=review,check=True)
    before=(root/path).read_bytes()
    after=(review/path).read_bytes()
    sources[path]={"before_sha256":hashlib.sha256(before).hexdigest(),
                   "after_sha256":hashlib.sha256(after).hexdigest(),"content":after.decode()}
assert not subprocess.check_output(["git","status","--porcelain"],cwd=root,text=True).strip()
report={"product_sha":os.environ["PRODUCT_SHA"],"product_modified":False,"approved":False,
        "scope":"safe formatting suggestions only; original full lint still blocks native tests",
        "files":sources}
Path("/tmp/cc-synthesis-style-sources.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps({"style_review_only":True,"changed_paths":changed,"original_product_unchanged":True}))
