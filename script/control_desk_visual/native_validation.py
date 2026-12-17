"""Run exact-source preview gates; keep all detailed reports restricted."""
import importlib.util, json, os, re, shlex, subprocess, sys
from pathlib import Path

ROOT = Path(os.environ["GITHUB_WORKSPACE"])
PRODUCT = ROOT / "product"
INFRA = ROOT / "infrastructure"
OUT = Path(os.environ["RUNNER_TEMP"]) / "cc-visual-native"
PLAN = json.loads((INFRA / "script/control_desk_visual/native_plan.json").read_text())
DB = "jrc_sd_bc_portal_concurrency_20261025_test"
CORPORATE = "corporate_gratuity_disposable"
RELATIONSHIP = "jrc_rel_v2_candidate_test"
CULTURE = "jrc_culture_test"
PRODUCT_PARENT = "02a7230c6ce5903d12386a7d98e19e9a7827eee6"
PUBLISHED_PARENT = "0da15be236ba43fcfc01ec0f65877321bcf0a38d"

def write(name, data):
    (OUT / name).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")

def run(name, args, *, db=DB, input=None, allowed=(0,), env_extra=None):
    environment = os.environ.copy()
    environment.pop("GH_TOKEN", None)
    environment.update(GITHUB_SHA=os.environ["SOURCE_SHA"], GITHUB_WORKSPACE=str(PRODUCT),
                       EXPECTED_INFRASTRUCTURE_SHA=os.environ["EXPECTED_INFRA_SHA"],
                       POSTGRES_DATABASE=db, BUNDLE_GEMFILE=str(PRODUCT / "Gemfile"),
                       SCHEMA=str(OUT / (db + "-schema.rb")))
    environment.update(env_extra or {})
    with (OUT / (name + ".log")).open("w") as log:
        result = subprocess.run(args, cwd=PRODUCT, env=environment, input=input, text=True,
                                stdout=log, stderr=subprocess.STDOUT, timeout=3600)
    write(name + "-exit.json", {"exit": result.returncode, "database": db})
    if result.returncode not in allowed: raise RuntimeError(name + " failed")
    return result.returncode

def git(*args):
    return subprocess.check_output(["git", *args], cwd=PRODUCT, stderr=subprocess.PIPE).decode().strip()

def rspec(name, arguments, *, db=DB, expected=None):
    path = OUT / (name + ".json")
    args = list(arguments)
    # The plan retains all original paths/exclusions, replacing report transport only.
    for flag in ("--out", "--output", "--format"):
        while flag in args:
            index = args.index(flag)
            del args[index:index + 2]
    run(name, ["bundle", "exec", "rspec", *args, "--format", "json", "--out", str(path)], db=db)
    report = json.loads(path.read_text())
    summary = report["summary"]
    assert summary["example_count"] == len(report["examples"]) > 0
    assert len({r["id"] for r in report["examples"]}) == len(report["examples"])
    assert all(summary[key] == 0 for key in ("failure_count", "pending_count", "errors_outside_of_examples_count"))
    assert all(row["status"] == "passed" for row in report["examples"])
    if name == "core-rspec":
        assert sum(e['file_path'].endswith('/native_main_privacy_spec.rb') for e in report['examples']) == 16
    for target in args:
        if not target.startswith('spec/'): continue
        assert any(row["file_path"].removeprefix("./") == target or row["file_path"].removeprefix("./").startswith(target + "/")
                   for row in report["examples"]), "Missing native path: " + target
    if expected is not None: assert summary["example_count"] == expected

def vue(name, arguments):
    path = OUT / (name + ".json")
    args = [a for a in arguments if not a.startswith("--reporter") and not a.startswith("--outputFile")]
    run(name, ["pnpm", "exec", "vitest", "run", *args, "--reporter=json", "--outputFile=" + str(path)])
    report = json.loads(path.read_text())
    assert report["success"] is True and report["numTotalTests"] == report["numPassedTests"] > 0
    assert all(report[key] == 0 for key in ("numFailedTests", "numPendingTests", "numTodoTests"))
    assert all(row["status"] == "passed" for row in report["testResults"])
    assert all(case["status"] == "passed" and not case.get("failureMessages")
               for row in report["testResults"] for case in row["assertionResults"])
    assert sum(len(f["assertionResults"]) for f in report["testResults"]) == report["numPassedTests"]
    for target in args:
        if not target.startswith("app/"): continue
        assert any(f["name"].endswith(target) or (target + "/") in f["name"] for f in report["testResults"]), "Missing Vue path: " + target
    text = (OUT / (name + ".log")).read_text()
    assert not re.search(r"Unhandled (?:Errors|Rejection|Exception)", text)

def identity():
    OUT.mkdir(exist_ok=True)
    assert not OUT.is_symlink()
    assert os.environ["GITHUB_REPOSITORY"] == "ClaudioHideki/jrc-conversas-lab2"
    assert os.environ["RUNNER_ENVIRONMENT"] == "github-hosted" and os.environ["GITHUB_EVENT_NAME"] == "workflow_dispatch"
    assert os.environ["GITHUB_RUN_ATTEMPT"] == "1"
    assert re.fullmatch("[0-9a-f]{40}", os.environ["SOURCE_SHA"])
    assert os.environ["EXPECTED_INFRA_SHA"] == os.environ["GITHUB_SHA"]
    assert git("rev-parse", "HEAD") == os.environ["SOURCE_SHA"] and not git("status", "--porcelain")
    generated = git("diff", "--name-only", "397484633661032550b5b30e5092f9a0a41fc9f4", "HEAD").splitlines()
    assert "db/schema.rb" in generated and set(generated).issubset({"db/schema.rb", "config/jrc_flow_ownership_guards.json", "deploy/jrc/MODULE-COMPOSITION-MANIFEST.json"}), "Unreviewed functional source change"
    assert os.environ["POSTGRES_HOST"] == "127.0.0.1" and os.environ["REDIS_URL"] == "redis://127.0.0.1:6379/15"
    assert not os.environ.get("DATABASE_URL") and not os.environ.get("RAILS_MASTER_KEY")
    for ref in (PRODUCT_PARENT, PUBLISHED_PARENT):
        subprocess.run(["git", "merge-base", "--is-ancestor", ref, "HEAD"], cwd=PRODUCT, check=True, capture_output=True)
    write("source.json", {"product": os.environ["SOURCE_SHA"], "infrastructure": os.environ["GITHUB_SHA"],
                         "tree": git("rev-parse", "HEAD^{tree}"), "parents_preserved": [PRODUCT_PARENT, PUBLISHED_PARENT]})

def database():
    for database in (DB, CORPORATE, RELATIONSHIP, CULTURE):
        run("schema-load-" + database, ["bundle", "exec", "rails", "db:create", "db:schema:load"],
            db=database, env_extra={"SCHEMA": str(PRODUCT / "db/schema.rb")})
        run("schema-idempotence-" + database, ["bundle", "exec", "rails", "db:migrate"], db=database)

def lint():
    files = git("diff", "--name-only", "--diff-filter=ACMR", "a24adc6dd8bb660f955b76cce0172ae1638deee2", "HEAD", "--", "*.rb").splitlines()
    run("ruby-lint", ["bundle", "exec", "rubocop", "--only", "Lint", "--format", "json", "--out", str(OUT / "ruby-lint.json"), *files])
    spec = importlib.util.spec_from_file_location("native_lint", PRODUCT / "script/jrc_call_center_lint.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    paths = PLAN["merged_ruby"]
    candidates = module.candidate_reports(paths)
    results = []
    for index, path in enumerate(paths):
        new = (PRODUCT / path).read_text()
        findings = []
        for parent_index, ref in enumerate((PRODUCT_PARENT, PUBLISHED_PARENT)):
            before = subprocess.run(["git", "show", ref + ":" + path], cwd=PRODUCT, capture_output=True, text=True)
            previous = []
            if before.returncode == 0:
                target = OUT / ("rubocop-parent-" + str(index) + "-" + str(parent_index) + ".json")
                run("rubocop-parent-" + str(index) + "-" + str(parent_index),
                    ["bundle", "exec", "rubocop", "--stdin", path, "--format", "json", "--out", str(target)],
                    input=before.stdout, allowed=(0, 1))
                previous = json.loads(target.read_text())["files"][0]["offenses"]
            added, _ = module.classify(previous, candidates[path], before.stdout if before.returncode == 0 else "", new)
            findings.append(added)
        # A finding is introduced only if neither preserved line already had it.
        keys = lambda rows: {json.dumps(row, sort_keys=True) for row in rows}
        introduced = keys(findings[0]) & keys(findings[1])
        results.append({"path": path, "introduced": [json.loads(r) for r in sorted(introduced)]})
    write("merged-ruby-style.json", results)
    assert all(not row["introduced"] for row in results), "New full-cop Ruby offenses remain"
    js = git("diff", "--name-only", "--diff-filter=ACMR", "a24adc6dd8bb660f955b76cce0172ae1638deee2", "HEAD", "--", "app/javascript").splitlines()
    js = [p for p in js if p.endswith((".js", ".vue"))]
    assert js
    run("eslint", ["pnpm", "exec", "eslint", *js])
    run("migration-guards", ["node", "--test", "script/validate_migration_timestamps.test.mjs",
                            "script/validate_ag_historical_migrations.test.mjs", "script/validate_ag_migration_identity.test.mjs"])
    run("migration-source-identity", ["node", "script/validate_ag_migration_identity.mjs"])
    run("ownership-manifest", ["node", "script/jrc_native_module_manifest.mjs"])
    run("ownership-manifest-tests", ["node", "--test", "deploy/jrc/module-manifest.test.mjs", "deploy/jrc/ownership-observer.test.mjs"])

def phase(name):
    identity()
    if name == "database": database()
    elif name == "lint": lint()
    elif name == "core": rspec("core-rspec", PLAN["core_rspec"])
    elif name == "concurrency": rspec("concurrency-rspec", PLAN["concurrency_rspec"], db=CORPORATE)
    elif name == "main":
        rspec("main-integration-rspec", PLAN["main_rspec"])
        rspec("culture-concurrency-rspec", ["spec/requests/jrc_culture/concurrency_spec.rb"], db=CULTURE, expected=1)
        rspec("approvals-backoffice-rspec", PLAN["corporate_rspec"], db=RELATIONSHIP)
    elif name == "vue":
        vue("core-vitest", PLAN["core_vue"])
        vue("consolidated-vitest", PLAN["additional_vue"])
    elif name == "finish":
        required = ["core-rspec", "concurrency-rspec", "main-integration-rspec", "culture-concurrency-rspec", "approvals-backoffice-rspec",
                    "core-vitest", "consolidated-vitest", "ruby-lint", "eslint", "migration-guards", "migration-source-identity",
                    "ownership-manifest", "ownership-manifest-tests"]
        for report in required:
            assert json.loads((OUT / (report + "-exit.json")).read_text())["exit"] == 0, report
        assert not git("status", "--porcelain")
        write("native-summary.json", {"source_sha": os.environ["SOURCE_SHA"], "infrastructure_sha": os.environ["GITHUB_SHA"],
              "passed": True, "required_results": required, "native_report_names": required[:5], "vue_report_names": required[5:7],
              "plan": PLAN, "external_provider_homologation": False, "image_built": False})
    else: raise RuntimeError("Unknown phase")
    print("Exact-source native phase completed; detailed evidence is restricted.")

if __name__ == "__main__":
    try: phase(sys.argv[1])
    except Exception as error:
        OUT.mkdir(exist_ok=True)
        write("failure-" + sys.argv[1] + ".json", {"phase": sys.argv[1], "type": type(error).__name__, "message": str(error)})
        print("Native validation failed; retrieve restricted diagnostics.", file=sys.stderr)
        sys.exit(1)
