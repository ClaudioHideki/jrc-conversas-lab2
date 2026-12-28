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
    with urllib.request.urlopen(request, timeout=300) as response:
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
        with urllib.request.build_opener(NoRedirect).open(request, timeout=300) as response:
            raw = response.read(expected + 1)
    except urllib.error.HTTPError as error:
        assert error.code == 302
        url = error.headers["Location"]
        parsed = urllib.parse.urlparse(url)
        assert parsed.scheme == "https" and parsed.hostname.endswith((".githubusercontent.com", ".blob.core.windows.net"))
        with urllib.request.urlopen(url, timeout=300) as response: raw = response.read(expected + 1)
    assert len(raw) == expected
    return raw

