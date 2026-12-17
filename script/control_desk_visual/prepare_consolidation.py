"""Consolidate reviewed public product sources only on an ephemeral Linux runner."""
import hashlib, json, os, re, subprocess, urllib.request
from pathlib import Path

REPO = "ClaudioHideki/jrc-conversas-lab2"
PRODUCT = "02a7230c6ce5903d12386a7d98e19e9a7827eee6"
RELEASE = "0da15be236ba43fcfc01ec0f65877321bcf0a38d"
MAIN = "e372e2392fe6b936c7404b926df6b70689ac3b65"
PREPARED_MAIN = "1acf551d1f357ee8a02422647390b4fc7cededd7"
TARGET = "codex/control-desk-visual-consolidada-20261217"
ROOT = Path(os.environ["GITHUB_WORKSPACE"])
SOURCE = ROOT / "product"
INFRA = ROOT / "infrastructure"
PLAN = INFRA / "script/control_desk_visual"
MARKER = re.compile(r"^<<<<<<<[^\n]*\n([\s\S]*?)^=======\n([\s\S]*?)^>>>>>>>[^\n]*\n", re.M)

def git(*args, check=True):
    return subprocess.run(["git", *args], cwd=SOURCE, capture_output=True, check=check)

def value(*args):
    return git(*args).stdout.decode().strip()

def public(path):
    request = urllib.request.Request("https://api.github.com/repos/" + REPO + "/" + path,
                                     headers={"Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(request, timeout=45) as response:
        return json.load(response)

def verify_refs():
    assert public("branches/main")["commit"]["sha"] == MAIN, "Main advanced; review before continuing"
    assert public("branches/codex/jrc-meet-agente-20261217")["commit"]["sha"] == RELEASE
    assert public("branches/codex/control-desk-native-context-20261216")["commit"]["sha"] == PRODUCT

def main():
    assert os.environ["GITHUB_REPOSITORY"] == REPO
    assert os.environ["GITHUB_EVENT_NAME"] == "workflow_dispatch"
    assert os.environ["GITHUB_RUN_ATTEMPT"] == "1"
    assert os.environ["RUNNER_ENVIRONMENT"] == "github-hosted"
    assert os.environ["GITHUB_SHA"] == os.environ["EXPECTED_INFRA_SHA"]
    assert value("rev-parse", "HEAD") == PRODUCT
    assert not value("status", "--porcelain")
    verify_refs()
    manifest = json.loads((PLAN / "sources.json").read_text())
    assert len(manifest) == len({r["path"] for r in manifest}) == 23
    for row in manifest:
        path = row["path"]
        assert path.startswith(("app/", "config/")) and ".." not in Path(path).parts
        assert not (SOURCE / "enterprise" / path).exists(), "Enterprise counterpart requires review: " + path
        data = (PLAN / "sources" / path).read_bytes()
        assert value("hash-object", str(PLAN / "sources" / path)) == row["git_blob"]
        changed = value("diff", "--name-only", PREPARED_MAIN, RELEASE, "--", path)
        assert not changed or path == "config/initializers/filter_parameter_logging.rb", "New concurrent source: " + path
    git("config", "user.name", "JRC Control Desk CI")
    git("config", "user.email", "control-desk-ci@users.noreply.github.com")
    git("switch", "--create", TARGET)
    merge = git("merge", "--no-commit", "--no-ff", RELEASE, check=False)
    assert merge.returncode in (0, 1)
    unresolved = value("diff", "--name-only", "--diff-filter=U").splitlines()
    print(json.dumps({"native_merge_conflicts": unresolved}))
    for path in ("ROADMAP.md", "TASKS.md", "docs/adr/README.md"):
        if path in unresolved:
            target = SOURCE / path
            body, count = MARKER.subn(lambda m: m[1] + ("\n" + m[2] if m[2] not in m[1] else ""), target.read_text())
            assert count > 0 and not MARKER.search(body)
            target.write_text(body)
            git("add", "--", path)
    # Temporary bootstrap only. A generated, tested PostgreSQL schema is mandatory before image construction.
    (SOURCE / "db/schema.rb").write_bytes(git("show", RELEASE + ":db/schema.rb").stdout)
    git("add", "--", "db/schema.rb")
    for row in manifest:
        path = row["path"]
        target = SOURCE / path
        target.parent.mkdir(parents=True, exist_ok=True)
        data = (PLAN / "sources" / path).read_bytes()
        if path == "config/initializers/filter_parameter_logging.rb":
            data = data.replace(b"+= [:csv]", b"+= [:csv, :signature_strokes, :document_photo]")
        target.write_bytes(data)
        git("add", "--", path)
    for locale, label in [("en", "Telephony monitoring"), ("pt_BR", "Monitoramento de telefonia")]:
        path = "app/javascript/dashboard/i18n/locale/" + locale + "/jrcContactCenter.json"
        target = SOURCE / path
        body = json.loads(target.read_text()) if target.exists() else {}
        monitor = body.setdefault("JRC_CONTACT_CENTER", {}).setdefault("NATIVE_PABX", {})
        assert monitor.get("MONITOR", label) == label
        monitor["MONITOR"] = label
        target.write_text(json.dumps(body, ensure_ascii=False, indent=2) + "\n")
        git("add", "--", path)

    # These are conflicts between two already-public test files, not private QA overlays.
    expected_tests = {
        "app/javascript/dashboard/routes/dashboard/crm/helpers/spec/creationFlows.spec.js": 9,
        "app/javascript/dashboard/routes/dashboard/inbox/HoyaInboxWorkspace.spec.js": 1,
        "app/javascript/dashboard/routes/dashboard/jrcAI/specs/JrcAiSettingsPage.spec.js": 2,
    }
    actual_tests = set(value("diff", "--name-only", "--diff-filter=U").splitlines())
    assert actual_tests == set(expected_tests), "Unreviewed conflict remains"
    for path, expected_count in expected_tests.items():
        target = SOURCE / path
        body = target.read_text()
        matches = list(MARKER.finditer(body))
        assert len(matches) == expected_count
        index = 0
        def resolve_test(match):
            nonlocal index
            current = index
            index += 1
            ours, theirs = match[1], match[2]
            if "creationFlows.spec.js" in path:
                # Keep contact/agent setup; adopt the current published product's tabs,
                # scoped selectors and post-save navigation contract.
                return ours if current == 0 else theirs
            if "HoyaInboxWorkspace.spec.js" in path:
                assert "onBeforeRouteLeave" in ours and "accountId" in theirs
                return ours.replace("useRoute: () => ({ query: {} }),",
                                    "useRoute: () => ({ params: { accountId: '1' }, query: {} }),")
            if current == 0:
                return ours + theirs
            # Both branches added independent NICO tests at the same insertion.
            # Close the former block and retain every test from the latter block.
            return ours + "  });\n\n" + theirs
        target.write_text(MARKER.sub(resolve_test, body))
        assert index == expected_count
        git("add", "--", path)

    remaining = value("diff", "--name-only", "--diff-filter=U").splitlines()
    if remaining:
        for path in remaining:
            text = (SOURCE / path).read_text()
            print(json.dumps({"unresolved_public_path": path, "hunks": [m.group(0) for m in MARKER.finditer(text)]}, ensure_ascii=False))
        raise AssertionError("Concurrent conflicts need explicit source review; no candidate pushed")
    assert not value("diff", "--name-only", "--diff-filter=U")
    for path in expected_tests:
        subprocess.run(["node", "--check", str(SOURCE / path)], check=True)
    migration_paths = sorted(p.relative_to(SOURCE).as_posix() for p in (SOURCE / "db/migrate").glob("*.rb"))
    versions = [Path(p).name[:14] for p in migration_paths]
    assert len(versions) == len(set(versions)), "Migration version collision"
    for ref in (PRODUCT, RELEASE):
        for path in value("ls-tree", "-r", "--name-only", ref, "--", "db/migrate").splitlines():
            if path.endswith(".rb"):
                assert (SOURCE / path).read_bytes() == git("show", ref + ":" + path).stdout, "Historical migration changed: " + path
    assert "signature_strokes" in (SOURCE / "config/initializers/filter_parameter_logging.rb").read_text()
    assert "ivr_draft" in (SOURCE / "config/initializers/filter_parameter_logging.rb").read_text()
    for path in value("diff", "--name-only", MAIN, RELEASE).splitlines():
        current = (SOURCE / path).read_bytes()
        if path == "config/routes.rb":
            # This file also contains Control Desk routes. Preserve both route sets,
            # rather than rejecting every legitimate addition to a shared file.
            published_routes = git("show", RELEASE + ":" + path).stdout.decode()
            marker = "          resources :jrc_meetings, only: [:index, :create, :update, :destroy] do"
            start = published_routes.index(marker)
            required = published_routes[start:published_routes.index("          end", start) + len("          end")]
            assert required.encode() in current, "Published Meet CRUD/start routes lost"
            assert b"draw :jrc_contact_center" in current, "Control Desk routes lost"
        else:
            assert current == git("show", RELEASE + ":" + path).stdout, "Published Meet update lost: " + path
    adr = SOURCE / "docs/adr/20261217-control-desk-published-image-consolidation.md"
    adr.write_text("# Control Desk and latest published image\n\n"
        "Candidate parents: Control Desk " + PRODUCT + " and published product " + RELEASE + ". "
        "Main reference " + MAIN + " remains unchanged. Reviewed application fixes preserve scope revocation, "
        "native telephony access, current NICO configuration and per-company survey consent. "
        "No supplier calls, grants, merge into main, registry push or deployment.\n\n"
        "The schema is temporarily the published main bootstrap. It must be regenerated from real isolated "
        "PostgreSQL migration and upgrade tests before any image is admitted. "
        "Earlier source approvals do not approve this new merged source. "
        "The unpublished image may be stored only in an owner-approved restricted draft release.\n")
    git("add", "--", str(adr.relative_to(SOURCE)))
    staged = value("diff", "--cached", "--name-only").splitlines()
    assert not any(p.startswith(("storage/", "tmp/", ".env", ".codex/")) for p in staged)
    verify_refs()
    git("commit", "-m", "feat(control-desk): preserve latest published modules in isolated candidate")
    assert not value("status", "--porcelain")
    sha = value("rev-parse", "HEAD")
    assert value("rev-list", "--parents", "-n", "1", "HEAD").split() == [sha, PRODUCT, RELEASE]
    receipt = {"product": sha, "parents": [PRODUCT, RELEASE], "main": MAIN,
               "functional_resolutions": len(manifest), "migrations": len(versions),
               "schema_native_validation_pending": True, "build_started": False}
    (Path(os.environ["RUNNER_TEMP"]) / "control-desk-consolidation.json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps(receipt))
    with open(os.environ["GITHUB_OUTPUT"], "a") as output:
        output.write("product_sha=" + sha + "\n")
    # Push is a separate reviewed step with a job-scoped ephemeral credential.

if __name__ == "__main__":
    main()
