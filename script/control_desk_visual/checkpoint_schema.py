"""Fast-forward only generated schema/manifests after the native preparation has passed."""
import base64, hashlib, json, os, subprocess, urllib.request
from pathlib import Path

ROOT = Path(os.environ["GITHUB_WORKSPACE"])
PRODUCT = ROOT / "product"
OUT = Path(os.environ["RUNNER_TEMP"]) / "cc-visual-preparation"
REPO = "ClaudioHideki/jrc-conversas-lab2"
BRANCH = "codex/control-desk-visual-consolidada-20261217"
OLD = "5f175405bd39c8ceb0aacb4f318ea494040e84a6"
MAIN = "e372e2392fe6b936c7404b926df6b70689ac3b65"
headers = {"Authorization": "Bearer " + os.environ["GH_TOKEN"], "Accept": "application/vnd.github+json"}

def api(path):
    with urllib.request.urlopen(urllib.request.Request("https://api.github.com/repos/" + REPO + path, headers=headers), timeout=45) as response:
        return json.load(response)

def git(*args):
    return subprocess.check_output(["git", *args], cwd=PRODUCT, stderr=subprocess.PIPE).decode().strip()

assert api("/branches/main")["commit"]["sha"] == MAIN
assert api("/branches/" + BRANCH)["commit"]["sha"] == OLD == git("rev-parse", "HEAD")
proof = json.loads((OUT / "preparation-proof.json").read_text())
assert proof["all_passed"] is True and proof["source_before"] == OLD
allowed = {"db/schema.rb", "config/jrc_flow_ownership_guards.json", "deploy/jrc/MODULE-COMPOSITION-MANIFEST.json"}
paths = git("diff", "--name-only").splitlines()
assert paths and set(paths).issubset(allowed)
for path in paths:
    assert hashlib.sha256((PRODUCT / path).read_bytes()).hexdigest() == proof["generated_product_files"][path]
git("config", "user.name", "JRC Control Desk CI")
git("config", "user.email", "control-desk-ci@users.noreply.github.com")
git("add", "--", *paths)
git("commit", "-m", "chore(control-desk): record native validated consolidated schema and source manifests")
sha = git("rev-parse", "HEAD")
assert not git("status", "--porcelain")
auth = "AUTHORIZATION: basic " + base64.b64encode(("x-access-token:" + os.environ["GH_TOKEN"]).encode()).decode()
env = os.environ.copy()
env.pop("GH_TOKEN", None)
env.update(GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="http.https://github.com/.extraheader", GIT_CONFIG_VALUE_0=auth)
result = subprocess.run(["git", "push", "--porcelain", "origin", "HEAD:refs/heads/" + BRANCH], cwd=PRODUCT, env=env, capture_output=True)
assert result.returncode == 0, "Non-force candidate push failed; output withheld"
assert api("/branches/" + BRANCH)["commit"]["sha"] == sha
proof["final_source_sha"] = sha
(OUT / "preparation-proof.json").write_text(json.dumps(proof, indent=2) + "\n")
with open(os.environ["GITHUB_OUTPUT"], "a") as output: output.write("product_sha=" + sha + "\n")
print(json.dumps({"product_sha": sha, "changed_product_files": paths, "main_untouched": True}))
