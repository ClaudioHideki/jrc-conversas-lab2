"""Push only the new isolated candidate branch; never overwrite a ref."""
import base64, json, os, subprocess, urllib.error, urllib.request
from pathlib import Path

REPO = "ClaudioHideki/jrc-conversas-lab2"
TARGET = "codex/control-desk-visual-consolidada-20261217"
ROOT = Path(os.environ["GITHUB_WORKSPACE"]) / "product"
token = os.environ["GH_TOKEN"]
headers = {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json"}
request = urllib.request.Request("https://api.github.com/repos/" + REPO + "/git/ref/heads/" + TARGET, headers=headers)
try:
    urllib.request.urlopen(request, timeout=45)
    raise AssertionError("Target already exists; preserve it and review")
except urllib.error.HTTPError as error:
    assert error.code == 404
receipt = json.loads((Path(os.environ["RUNNER_TEMP"]) / "control-desk-consolidation.json").read_text())
assert receipt["product"] == os.environ["EXPECTED_PRODUCT"]
assert receipt["schema_native_validation_pending"] is True
auth = "AUTHORIZATION: basic " + base64.b64encode(("x-access-token:" + token).encode()).decode()
env = os.environ.copy()
env.pop("GH_TOKEN", None)
env.update(GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="http.https://github.com/.extraheader", GIT_CONFIG_VALUE_0=auth)
result = subprocess.run(["git", "push", "--porcelain", "origin", "HEAD:refs/heads/" + TARGET],
                        cwd=ROOT, env=env, capture_output=True)
assert result.returncode == 0, "Candidate push failed; credential-bearing output withheld"
with urllib.request.urlopen(urllib.request.Request(request.full_url, headers=headers), timeout=45) as response:
    remote = json.load(response)
assert remote["object"]["sha"] == receipt["product"]
print(json.dumps({"isolated_branch": TARGET, "remote_sha_verified": receipt["product"], "main_modified": False, "image_built": False}))
