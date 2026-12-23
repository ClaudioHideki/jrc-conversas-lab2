"""Keep this run's synthetic diagnostics in the owner-approved restricted draft."""
import hashlib, io, json, os, re, sys, urllib.error, urllib.parse, urllib.request, zipfile
from pathlib import Path

REPO = "ClaudioHideki/jrc-conversas-lab2"
RELEASE = 486916125
API = "https://api.github.com/repos/" + REPO
TOKEN = os.environ["GH_TOKEN"]
HEADERS = {"Authorization": "Bearer " + TOKEN, "Accept": "application/vnd.github+json",
           "X-GitHub-Api-Version": "2026-03-10", "Cache-Control": "no-cache"}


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

def api(url, data=None, content_type="application/json"):
    assert urllib.parse.urlparse(url).hostname in ("api.github.com", "uploads.github.com")
    request = urllib.request.Request(url, data=data, headers={**HEADERS, "Content-Type": content_type},
                                     method="GET" if data is None else "POST")
    with urllib.request.urlopen(request, timeout=90) as response:
        return json.load(response)

def denied(url):
    import time
    # Retry transient anonymous rate limits only. Neither a redirect nor an
    # ambiguous response is evidence of protection. Always require HTTP 404.
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args): return None
    for attempt in range(4):
        try:
            request = urllib.request.Request(url, headers={"Cache-Control": "no-cache"})
            with urllib.request.build_opener(NoRedirect).open(request, timeout=45):
                raise RuntimeError("Anonymous access was possible; stop")
        except urllib.error.HTTPError as error:
            if error.code == 404:
                return
            print("Anonymous verification HTTP status", error.code, flush=True)
            if error.code not in (403, 429, 500, 502, 503, 504) or attempt == 3:
                raise
            retry = error.headers.get("Retry-After", "15")
            delay = int(retry) if retry.isdecimal() else 15
            reset = error.headers.get("X-RateLimit-Reset", "")
            if error.headers.get("X-RateLimit-Remaining") == "0" and reset.isdecimal():
                delay = max(delay, int(reset) - int(time.time()) + 2)
            # Respect the runner's shared anonymous API reset, within the job timeout.
            # The only acceptable privacy response remains a fresh 404.
            if delay > 3605:
                raise
            print('Awaiting anonymous verification in seconds',max(10,delay),flush=True)
            time.sleep(max(10, delay))
    raise RuntimeError("Draft privacy not proven")

def recover(asset, expected):
    request = urllib.request.Request(asset["url"], headers={**HEADERS, "Accept": "application/octet-stream"})
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args): return None
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=90) as response:
            raw = response.read(expected + 1)
    except urllib.error.HTTPError as error:
        assert error.code == 302
        url = error.headers["Location"]
        parsed = urllib.parse.urlparse(url)
        assert parsed.scheme == "https" and parsed.hostname.endswith((".githubusercontent.com", ".blob.core.windows.net"))
        with urllib.request.urlopen(url, timeout=90) as response: raw = response.read(expected + 1)
    assert len(raw) == expected
    return raw

def sanitize(text):
    text = re.sub(r"\x1b\[[0-9;]*[mK]", "", text).replace(TOKEN, "[REDACTED]")
    text = re.sub(r"(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})", "[REDACTED]", text)
    text = re.sub(r"(?s)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----.*?-----END (?:RSA |EC |OPENSSH )?PRIVATE KEY-----",
                  "[REDACTED PRIVATE KEY]", text)
    text = re.sub(r"(?im)^([^\n]*(?:Authorization|Set-Cookie|access-token|client-secret|api[_-]key|password)\s*[:=]\s*)[^\n]+",
                  r"\1[REDACTED]", text)
    assert not re.search(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----", text)
    return text

def sanitize_report(raw, suffix):
    text = raw.decode("utf-8", errors="replace")
    if suffix != ".json":
        return sanitize(text).encode()
    try:
        body = json.loads(text)
    except ValueError:
        # Preserve an interrupted report as diagnostics; an acceptance gate must reject it.
        return sanitize(text).encode()
    def walk(value):
        if isinstance(value, dict):
            return {key: "[REDACTED]" if re.fullmatch(
                r"(?i)(password|secret|authorization|cookie|set-cookie|access[-_]token|refresh[-_]token|api[-_]key|client[-_]secret)", key)
                else walk(item) for key, item in value.items()}
        if isinstance(value, list):
            return [walk(item) for item in value]
        if isinstance(value, str):
            return sanitize(value)
        return value
    return (json.dumps(walk(body), ensure_ascii=False, indent=2) + "\n").encode()

def main():
    phase = sys.argv[1]
    partial = {"diagnostic-lint": ("ruby-", "rails-dumper-", "merged-", "eslint", "failure-lint", "migration-", "ownership-"),
               "diagnostic-core": ("core-rspec", "failure-core"),
               "diagnostic-concurrency": ("concurrency-rspec", "failure-concurrency"),
               "diagnostic-main": ("main-integration-", "culture-concurrency-", "approvals-backoffice-", "failure-main"),
               "diagnostic-vue": ("core-vitest", "consolidated-vitest", "failure-vue")}
    assert phase in ("preparation", "native", "build") or phase in partial
    assert os.environ["GITHUB_REPOSITORY"] == REPO and os.environ["RUNNER_ENVIRONMENT"] == "github-hosted"
    assert os.environ["GITHUB_RUN_ATTEMPT"] == "1" and os.environ["GITHUB_SHA"] == os.environ["EXPECTED_INFRA_SHA"]
    root = Path(os.environ["RUNNER_TEMP"]) / ("cc-visual-" + ("native" if phase in partial else phase))
    assert root.exists() and root.is_dir() and not root.is_symlink()
    release = api(API + "/releases/" + str(RELEASE))
    release["assets"]=draft_assets()
    assert release["draft"] is True and release["published_at"] is None
    denied(release["url"])
    name = "control-desk-" + phase + "-" + os.environ["GITHUB_RUN_ID"] + "-1.zip"
    assert all(row["name"] != name for row in release["assets"]), "Never overwrite previous evidence"
    files = []
    total = 0
    for file in sorted(root.rglob("*")):
        if not file.is_file(): continue
        assert not file.is_symlink()
        if file.suffix not in (".json", ".log", ".rb", ".txt", ".png"):
            continue  # Do not archive database/cache/atomic-temporary files.
        relative = file.relative_to(root).as_posix()
        assert not relative.startswith(("/", ".")) and ".." not in Path(relative).parts
        if phase in partial and not relative.startswith(partial[phase]): continue
        raw = file.read_bytes()
        assert len(raw) <= 32 * 1024**2
        if file.suffix not in (".png", ".rb"):
            raw = sanitize_report(raw, file.suffix)
        else:
            assert TOKEN.encode() not in raw
        total += len(raw)
        assert total <= 128 * 1024**2
        files.append((relative, raw))
    assert files, "Diagnostics must not be absent"
    manifest = {path: {"sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)} for path, raw in files}
    metadata = {"phase": phase, "source_sha": os.environ["SOURCE_SHA"], "infrastructure_sha": os.environ["GITHUB_SHA"],
                "run": int(os.environ["GITHUB_RUN_ID"]), "attempt": 1, "job_status": os.environ["EVIDENCE_JOB_STATUS"],
                "synthetic_only": True, "files": manifest}
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for path, raw in files: archive.writestr(path, raw)
        archive.writestr("MANIFEST.json", json.dumps(metadata, ensure_ascii=False, indent=2) + "\n")
    raw = buffer.getvalue()
    digest = hashlib.sha256(raw).hexdigest()
    upload = release["upload_url"].split("{", 1)[0] + "?name=" + urllib.parse.quote(name)
    asset = api(upload, raw, "application/zip")
    assert asset["state"] == "uploaded" and asset["size"] == len(raw) and asset["digest"] == "sha256:" + digest
    recovered = recover(asset, len(raw))
    assert recovered == raw and hashlib.sha256(recovered).hexdigest() == digest
    archive = zipfile.ZipFile(io.BytesIO(recovered))
    assert archive.testzip() is None and len(archive.namelist()) == len(set(archive.namelist()))
    for path, expected in manifest.items():
        data = archive.read(path)
        assert len(data) == expected["bytes"] and hashlib.sha256(data).hexdigest() == expected["sha256"]
    denied(asset["url"])
    denied(asset["browser_download_url"])
    current = api(API + "/releases/" + str(RELEASE))
    assert current["draft"] is True and current["published_at"] is None
    receipt = {"phase": phase, "release_id": RELEASE, "asset_id": asset["id"], "sha256": digest,
               "bytes": len(raw), "source_sha": os.environ["SOURCE_SHA"], "recovery_verified": True,
               "anonymous_access_denied": True}
    print(json.dumps(receipt))
    with open(os.environ["GITHUB_OUTPUT"], "a") as output:
        output.write("asset_id=" + str(asset["id"]) + "\nsha256=" + digest + "\n")
        output.write("bytes=" + str(len(raw)) + "\n")

if __name__ == "__main__":
    try: main()
    except Exception as error:
        import traceback
        line = traceback.extract_tb(error.__traceback__)[-1].lineno
        print("Restricted evidence preservation failed: " + type(error).__name__ + " at verifier line " + str(line), file=sys.stderr)
        sys.exit(1)
