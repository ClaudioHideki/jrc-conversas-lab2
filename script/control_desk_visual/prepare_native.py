"""Validate real disposable PostgreSQL migrations; publish only generated product files."""
import hashlib, json, os, re, subprocess, sys, urllib.request
from pathlib import Path
from schema_equivalence import canonical

REPO = "ClaudioHideki/jrc-conversas-lab2"
SOURCE_SHA = "397484633661032550b5b30e5092f9a0a41fc9f4"
PUBLISHED = "0da15be236ba43fcfc01ec0f65877321bcf0a38d"
MAIN = "e372e2392fe6b936c7404b926df6b70689ac3b65"
CONTROL_DESK = "02a7230c6ce5903d12386a7d98e19e9a7827eee6"
BASE = "a24adc6dd8bb660f955b76cce0172ae1638deee2"
BRANCH = "codex/control-desk-visual-consolidada-20261217"
ROOT = Path(os.environ["GITHUB_WORKSPACE"])
PRODUCT = ROOT / "product"
INFRA = ROOT / "infrastructure"
OUT = Path(os.environ["RUNNER_TEMP"]) / "cc-visual-preparation"
DATABASES = ["jrc_cd_visual_fresh_20261217_test", "jrc_cd_visual_upgrade_20261217_test", "jrc_cd_visual_reload_20261217_test"]
PRIVATE_SPEC = "spec/requests/api/v1/accounts/jrc_contact_center/native_main_privacy_spec.rb"

def git(root, *args):
    return subprocess.check_output(["git", *args], cwd=root, stderr=subprocess.PIPE).decode().strip()

def write(name, data):
    (OUT / name).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")

def command(name, args, *, root=PRODUCT, db=None, extra=None):
    env = os.environ.copy()
    env.pop("GH_TOKEN", None)
    env.update(BUNDLE_GEMFILE=str(PRODUCT / "Gemfile"), POSTGRES_DATABASE=db or DATABASES[0],
               SCHEMA=str(OUT / "unused-schema.rb"), RAILS_ENV="test")
    if extra: env.update(extra)
    with (OUT / (name + ".log")).open("w") as output:
        result = subprocess.run(args, cwd=root, env=env, stdout=output, stderr=subprocess.STDOUT, timeout=1800)
    write(name + "-exit.json", {"exit": result.returncode})
    if result.returncode: raise RuntimeError(name + " failed; diagnostics remain restricted")

def rails(name, root, db, *args, extra=None):
    command(name, ["bundle", "exec", "ruby", str(root / "bin/rails"), *args], root=root, db=db, extra=extra)

def probe(name, root, db, mode="probe", snapshot=None):
    target = snapshot or str(OUT / (name + ".json"))
    rails(name, root, db, "runner", str(INFRA / "script/control_desk_visual/database_structure.rb"),
          extra={"CC_DATABASE_MODE": mode, "CC_DATABASE_SNAPSHOT": target,
                 "CC_DATABASE_BASELINE": "1" if name.endswith("-before") and root in (ROOT / "bootstrap-base", ROOT / "bootstrap-published") else "0"})
    return json.loads(Path(target).read_text())

def identity():
    assert os.environ["GITHUB_REPOSITORY"] == REPO and os.environ["GITHUB_EVENT_NAME"] == "workflow_dispatch"
    assert os.environ["RUNNER_ENVIRONMENT"] == "github-hosted" and os.environ["GITHUB_RUN_ATTEMPT"] == "1"
    assert os.environ["GITHUB_SHA"] == os.environ["EXPECTED_INFRA_SHA"]
    assert git(PRODUCT, "rev-parse", "HEAD") == SOURCE_SHA
    assert not git(PRODUCT, "status", "--porcelain")
    assert not os.environ.get("DATABASE_URL") and not os.environ.get("RAILS_MASTER_KEY")
    assert not any(os.environ.get(key) for key in ["SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "OPENAI_API_KEY", "AWS_SECRET_ACCESS_KEY"])
    for ref in [CONTROL_DESK, PUBLISHED]:
        subprocess.run(["git", "merge-base", "--is-ancestor", ref, "HEAD"], cwd=PRODUCT, check=True, capture_output=True)
    for key, expected in [
        ("OWNED_POSTGRES_ID", "pgvector/pgvector:pg16@sha256:7b822b0aac60967beb1ea5e576b8602c94c300a157d187f385ae3e0da199b90a"),
        ("OWNED_REDIS_ID", "redis:7.4.0-alpine@sha256:c35af3bbcef51a62c8bae5a9a563c6f1b60d7ebaea4cb5a3ccbcc157580ae098")]:
        row = json.loads(subprocess.check_output(["docker", "inspect", os.environ[key]]))[0]
        assert row["Config"]["Image"] == expected and row["State"]["Running"]

def migration_inventory():
    rows = git(PRODUCT, "ls-tree", "-r", "--name-only", "HEAD", "--", "db/migrate").splitlines()
    rows = [p for p in rows if re.fullmatch(r"db/migrate/\d{14}_[a-zA-Z0-9_]+\.rb", p)]
    versions = sorted(Path(path).name[:14] for path in rows)
    assert len(versions) == len(set(versions))
    audit = []
    for ref in [CONTROL_DESK, PUBLISHED]:
        for path in git(PRODUCT, "ls-tree", "-r", "--name-only", ref, "--", "db/migrate", "db/functions").splitlines():
            if not path.endswith((".rb", ".sql")): continue
            original = subprocess.check_output(["git", "show", ref + ":" + path], cwd=PRODUCT)
            assert (PRODUCT / path).read_bytes() == original, "Historical Ruby/SQL identity changed"
            audit.append({"source": ref, "path": path, "sha256": hashlib.sha256(original).hexdigest()})
    candidate_only = git(PRODUCT, "diff", "--no-renames", "--name-only", "--diff-filter=A", PUBLISHED, "HEAD", "--", "db/migrate").splitlines()
    assert len(candidate_only) == 30
    write("migration-identity.json", {"unchanged_sources": audit, "all_versions": versions, "candidate_only": candidate_only})
    command("original-migration-guard-tests", ["node", "--test", "script/validate_migration_timestamps.test.mjs",
            "script/validate_ag_historical_migrations.test.mjs", "script/validate_ag_migration_identity.test.mjs"])
    command("original-migration-source-identity", ["node", "script/validate_ag_migration_identity.mjs"])
    return versions

def run():
    identity()
    OUT.mkdir(exist_ok=True)
    assert OUT.is_dir() and not OUT.is_symlink()
    command("schema-equivalence-regressions", [sys.executable, "-B", str(INFRA / "script/control_desk_visual/test_schema_equivalence.py")])
    versions = migration_inventory()
    for name, ref in [("bootstrap-base", BASE), ("bootstrap-published", PUBLISHED)]:
        target = ROOT / name
        assert not target.exists()
        subprocess.run(["git", "worktree", "add", "--detach", str(target), ref], cwd=PRODUCT, check=True, capture_output=True)
        assert (target / "Gemfile").read_bytes() == (PRODUCT / "Gemfile").read_bytes()
        assert (target / "Gemfile.lock").read_bytes() == (PRODUCT / "Gemfile.lock").read_bytes()
    states = {}
    for label, baseline, db in [
        ("fresh", ROOT / "bootstrap-base", DATABASES[0]),
        ("upgrade", ROOT / "bootstrap-published", DATABASES[1])]:
        rails(label + "-baseline", baseline, db, "db:create", "db:schema:load", extra={"SCHEMA": str(baseline / "db/schema.rb")})
        before = probe(label + "-before", baseline, db)
        if label == "upgrade":
            probe("upgrade-seed", baseline, db, "seed", str(OUT / "preserved-rows.json"))
        schema = OUT / (label + "-schema.rb")
        rails(label + "-migrate", PRODUCT, db, "db:migrate", extra={"SCHEMA": str(schema)})
        after = probe(label + "-after", PRODUCT, db)
        assert after["versions"] == versions
        rails(label + "-idempotent", PRODUCT, db, "db:migrate", extra={"SCHEMA": str(schema)})
        repeat = probe(label + "-repeat", PRODUCT, db)
        assert repeat == after, "Second migration changed actual database state"
        if label == "upgrade":
            probe("upgrade-preserved", PRODUCT, db, "verify", str(OUT / "preserved-rows.json"))
        pending = sorted(set(versions) - set(before["versions"]))
        assert len(pending) == (53 if label == "fresh" else 30), "Unreviewed pending migration count"
        assert schema.is_file() and schema.stat().st_size > 100000
        states[label] = after
        write(label + "-proof.json", {"product_before_schema": SOURCE_SHA, "baseline": BASE if label == "fresh" else PUBLISHED,
              "pending_versions": pending, "idempotent": True, "all_migrations_executed": True,
              "schema_sha256": hashlib.sha256(schema.read_bytes()).hexdigest(), "original_rows_preserved": 4 if label == "upgrade" else 0})
    assert canonical(states["fresh"]) == canonical(states["upgrade"]), "Fresh and populated upgrade structures differ"
    generated = OUT / "upgrade-schema.rb"
    rails("independent-schema-load", PRODUCT, DATABASES[2], "db:create", "db:schema:load", extra={"SCHEMA": str(generated)})
    reloaded = probe("schema-reloaded", PRODUCT, DATABASES[2])
    assert canonical(reloaded) == canonical(states["upgrade"]), "Independent schema reload structure differs"
    rails("independent-schema-idempotence", PRODUCT, DATABASES[2], "db:migrate", extra={"SCHEMA": str(OUT / "reload-schema.rb")})
    assert canonical(probe("schema-repeat", PRODUCT, DATABASES[2])) == canonical(reloaded)
    # Verify the actual account/unit/revocation regressions before recording the generated schema.
    command("native-privacy", ["bundle", "exec", "rspec", PRIVATE_SPEC, "--format", "json", "--out", str(OUT / "native-privacy.json")])
    report = json.loads((OUT / "native-privacy.json").read_text())
    summary = report["summary"]
    assert summary["example_count"] == len(report["examples"]) == 16
    assert all(summary[key] == 0 for key in ["failure_count", "pending_count", "errors_outside_of_examples_count"])
    assert all(row["status"] == "passed" for row in report["examples"])
    (PRODUCT / "db/schema.rb").write_bytes(generated.read_bytes())
    command("ownership-manifests-refresh", ["node", "script/jrc_native_module_manifest.mjs", "--write"])
    command("ownership-manifests-verify", ["node", "script/jrc_native_module_manifest.mjs"])
    command("module-guard-tests", ["node", "--test", "deploy/jrc/ownership-observer.test.mjs", "deploy/jrc/module-manifest.test.mjs"])
    allowed = ["db/schema.rb", "config/jrc_flow_ownership_guards.json", "deploy/jrc/MODULE-COMPOSITION-MANIFEST.json"]
    changed = git(PRODUCT, "diff", "--name-only").splitlines()
    assert changed and set(changed).issubset(allowed), "Unexpected generated product change"
    write("preparation-proof.json", {"source_before": SOURCE_SHA, "source_schema_sha256": hashlib.sha256(generated.read_bytes()).hexdigest(),
          "published": PUBLISHED, "control_desk": CONTROL_DESK, "main": MAIN, "fresh_migrations": 53, "upgrade_migrations": 30,
          "historical_Ruby_SQL_unchanged": True, "idempotent": True, "independent_schema_reload": True,
          "preserved_synthetic_rows": 4, "native_privacy_examples": 16, "all_passed": True, "native_enum_validation": True, "columns_and_indexes_compared": True,
          "generated_product_files": {p: hashlib.sha256((PRODUCT / p).read_bytes()).hexdigest() for p in changed}})
    print("Native preparation completed; reports are restricted.")

if __name__ == "__main__":
    try: run()
    except Exception as error:
        if OUT.exists():
            write("failure.json", {"error_type": type(error).__name__, "message": str(error), "source": __import__("traceback").format_exc()})
        print("Native preparation failed; preserve restricted diagnostics.", file=sys.stderr)
        sys.exit(1)
