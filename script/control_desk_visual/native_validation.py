"""Run exact-source preview gates; keep all detailed reports restricted."""
import hashlib, importlib.util, json, os, re, shlex, subprocess, sys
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
    environment.update(PRODUCT_SHA=os.environ["SOURCE_SHA"], GITHUB_SHA=os.environ["SOURCE_SHA"], GITHUB_WORKSPACE=str(PRODUCT),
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
    schema_source = "13b4cb950176192d0c07ee430d07aa907651a604"
    approved = ["app/controllers/api/v1/accounts/call_history_controller.rb","app/controllers/api/v1/accounts/jrc_contact_center/supervisor_controller.rb","app/javascript/dashboard/i18n/locale/pt_BR/index.js","app/javascript/dashboard/routes/dashboard/crm/views/settings/OrganizationalStructureSettings.vue","app/javascript/dashboard/routes/dashboard/inbox/InboxVoicePanel.spec.js","app/javascript/dashboard/routes/dashboard/jrcAI/specs/JrcAiSettingsPage.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeTeamEditors.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/interface.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxNativePage.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/visual/CallExperiencePage.spec.js","app/javascript/dashboard/routes/dashboard/videoConference/JrcMeetRooms.spec.js","script/jrc_call_center_e2e_seed.rb","spec/requests/api/v1/accounts/jrc_contact_center/extensions_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/native_main_privacy_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/quality_reviews_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_customer_links_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_internal_shares_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_report_exports_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recordings_spec.rb","spec/requests/api/v1/accounts/pabx_spec.rb","spec/services/jrc_contact_center/recording_customer_link_audit_spec.rb","spec/services/jrc_relationship/automatic_service_desk_surveys_spec.rb","spec/support/contact_center_ending_nico.rb","spec/support/contact_center_quality_review.rb","spec/support/contact_center_recording_archives.rb","tests/playwright/tests/e2e/ui/call-center-pabx-readiness-native.mjs","tests/playwright/tests/e2e/ui/call-center-pause-approval-native.mjs","tests/playwright/tests/e2e/ui/call-center-speech-provider-native.mjs"]
    assert git("rev-parse","HEAD") == "5dea05d1962b5e4d0af927c519d014229a95a410"
    assert git("rev-parse", "HEAD^^^") == "68aeb59c591d54203742488e97d2d1743f5e2d46"
    assert git("rev-parse", "HEAD^^^^") == "9bda3acb50a25ced057ef87a7016ceb354dc55d0"
    assert git("diff","--no-renames","--name-only","HEAD^^^","HEAD^^").splitlines() == ['app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue']
    reviewed = ['ROADMAP.md', 'TASKS.md', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md']
    assert git("diff", "--no-renames", "--name-only", "HEAD^^^^", "HEAD^^").splitlines() == reviewed
    assert git("diff", "--no-renames", "--name-only", schema_source, "HEAD^^^^").splitlines() == approved
    assert git("diff", "--no-renames", "--name-only", schema_source, "HEAD^^").splitlines() == sorted(approved+reviewed)
    assert git("rev-parse", "HEAD^^") == "b433ac32f145f56575abd5f232d0f0c53bfcbff8"
    current=['ROADMAP.md', 'TASKS.md', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/layout.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/navigationPermissions.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/routes.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb', 'app/policies/jrc_contact_center/module_policy.rb', 'docs/adr/20261218-control-desk-navegacao-administrativa.md']
    assert git("diff","--no-renames","--name-only","HEAD^^","HEAD^").splitlines() == current
    assert git("diff","--no-renames","--name-only",schema_source,"HEAD^").splitlines() == sorted(set(approved+reviewed+current))
    assert git("rev-parse", "HEAD^") == "029628800ccb496d9eafcfc50cd766f3ff9550d5"
    assert git("diff","--no-renames","--name-only","HEAD^","HEAD").splitlines() == ["app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js"]
    assert git("diff","--no-renames","--name-only",schema_source,"HEAD").splitlines() == sorted(set(approved+reviewed+current))
    subprocess.run(["git","merge-base","--is-ancestor",schema_source,"HEAD"],cwd=PRODUCT,check=True,capture_output=True)
    generated = git("diff", "--name-only", "397484633661032550b5b30e5092f9a0a41fc9f4", schema_source).splitlines()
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
    # The Rails dumper emits a block even when the only column is the primary key.
    # Retain syntax and every Lint cop. Accept only the already reloaded, byte-identical generated form.
    schema = "db/schema.rb"
    assert schema in files
    assert (PRODUCT / schema).read_bytes() == subprocess.check_output(["git","show","13b4cb950176192d0c07ee430d07aa907651a604:"+schema],cwd=PRODUCT)
    run("schema-syntax", ["bundle", "exec", "ruby", "-c", schema])
    check = OUT/"rails-dumper-lint.json"
    status = run("rails-dumper-lint", ["bundle","exec","rubocop","--only","Lint","--format","json","--out",str(check),schema],allowed=(0,1))
    inspected = json.loads(check.read_text())
    assert inspected["summary"]["inspected_file_count"] == 1
    row, = inspected["files"]
    assert row["path"].removeprefix("./") == schema
    if status:
        issue, = row["offenses"]
        line = issue["location"]["start_line"] - 1
        assert issue["cop_name"] == "Lint/EmptyBlock" and (PRODUCT/schema).read_text().splitlines()[line:line+2] == ["  create_table \"jrc_contact_center_ending_scope_accounts\", primary_key: \"account_id\", id: :bigint, default: nil, comment: \"jrc_cc_ending_action_scopes_v1:b930f5ca3754d6a9ea97fb0e1e064fdeb25265f4b9a5eb42decc0da111f0b3bb\", force: :cascade do |t|", "  end"]
    else: assert not row["offenses"]
    files.remove(schema)
    run("ruby-lint", ["bundle", "exec", "rubocop", "--only", "Lint", "--format", "json", "--out", str(OUT / "ruby-lint.json"), *files])
    stats=json.loads((OUT / "ruby-lint.json").read_text())["summary"]
    assert stats["offense_count"]==0 and stats["inspected_file_count"]==len(files)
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
        def roster(names, count, digest):
            cases=[row["id"] for n in names for row in json.loads((OUT/(n+".json")).read_text())["examples"]]
            assert len(cases)==len(set(cases))==count, "Unexpected native inventory"
            assert hashlib.sha256("\n".join(sorted(cases)).encode()).hexdigest()==digest, "Native example IDs changed"
        roster(required[:2],4412,"f239e2a35ef59078da6aaa138ea415bc99f0753a8a8c61db687d8ba68a8e222e")
        roster(required[2:3],119,"334bfded91d8414b75c99f4f5a4ab7392bf9847b1bd0b224fd652319a9d716af")
        assert json.loads((OUT/"core-vitest.json").read_text())["numPassedTests"]>=3180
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
