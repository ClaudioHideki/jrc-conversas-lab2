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
    assert git("rev-parse","5dea05d1962b5e4d0af927c519d014229a95a410") == "5dea05d1962b5e4d0af927c519d014229a95a410"
    assert git("rev-parse", "5dea05d1962b5e4d0af927c519d014229a95a410^^^") == "68aeb59c591d54203742488e97d2d1743f5e2d46"
    assert git("rev-parse", "5dea05d1962b5e4d0af927c519d014229a95a410^^^^") == "9bda3acb50a25ced057ef87a7016ceb354dc55d0"
    assert git("diff","--no-renames","--name-only","5dea05d1962b5e4d0af927c519d014229a95a410^^^","5dea05d1962b5e4d0af927c519d014229a95a410^^").splitlines() == ['app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue']
    reviewed = ['ROADMAP.md', 'TASKS.md', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md']
    assert git("diff", "--no-renames", "--name-only", "5dea05d1962b5e4d0af927c519d014229a95a410^^^^", "5dea05d1962b5e4d0af927c519d014229a95a410^^").splitlines() == reviewed
    assert git("diff", "--no-renames", "--name-only", schema_source, "5dea05d1962b5e4d0af927c519d014229a95a410^^^^").splitlines() == approved
    assert git("diff", "--no-renames", "--name-only", schema_source, "5dea05d1962b5e4d0af927c519d014229a95a410^^").splitlines() == sorted(approved+reviewed)
    assert git("rev-parse", "5dea05d1962b5e4d0af927c519d014229a95a410^^") == "b433ac32f145f56575abd5f232d0f0c53bfcbff8"
    current=['ROADMAP.md', 'TASKS.md', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/layout.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/navigationPermissions.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/routes.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb', 'app/policies/jrc_contact_center/module_policy.rb', 'docs/adr/20261218-control-desk-navegacao-administrativa.md']
    assert git("diff","--no-renames","--name-only","5dea05d1962b5e4d0af927c519d014229a95a410^^","5dea05d1962b5e4d0af927c519d014229a95a410^").splitlines() == current
    assert git("diff","--no-renames","--name-only",schema_source,"5dea05d1962b5e4d0af927c519d014229a95a410^").splitlines() == sorted(set(approved+reviewed+current))
    assert git("rev-parse", "5dea05d1962b5e4d0af927c519d014229a95a410^") == "029628800ccb496d9eafcfc50cd766f3ff9550d5"
    assert git("diff","--no-renames","--name-only","5dea05d1962b5e4d0af927c519d014229a95a410^","5dea05d1962b5e4d0af927c519d014229a95a410").splitlines() == ["app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js"]
    assert git("diff","--no-renames","--name-only",schema_source,"5dea05d1962b5e4d0af927c519d014229a95a410").splitlines() == sorted(set(approved+reviewed+current))
    assert git("rev-parse","HEAD")=="4dc74ffbbf498455847a36164cd2a6aa1bf333f5"
    files={'ROADMAP.md': '177abbde493f3d416653bb554dd9bca53d86ae6c164979cf8e2d00c26f2f4c10', 'TASKS.md': 'e80983d51ab50852f4bd6fa86bf245f1665585a876d62fddf841f261f24339c7', 'app/controllers/api/v1/accounts/base_controller.rb': 'f75b1b1df9045a2e2c05a64f48eed52be77bccbd1d752cf85030e19c9d4941f7', 'app/controllers/api/v1/accounts/jrc_contact_center/access_authorizations_controller.rb': 'c2ef0338c979c82d0b8f05ea6d52a48dddaffc84bb9bfcc017a90068442e2e9c', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb': '67fecb598b63c4006f42da2e9b9284151e0b65335e9b823cbff71b27e4d223a9', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue': '2bd93741113aad91a90a4eaed108f335cda88557ff9015806ea8294353cf56b4', 'app/javascript/dashboard/helper/agentModuleAccess.js': 'ead5b8009bd5c6c4d1bf5950701a8785f9073f3376de4a95b14863bf222ffb1f', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': '222f85a3e2cea25c800afe384e8d202254db464430fd6d7027622e71df7d8314', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js': '15d042f6ba386cff6987761c9804c8c47ee47c2a4bab5a514a26853dcd66f16b', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue': '7633c2e4826b313c510b8aee38df3fec42a1664398366e43fbd77469871ea898', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue': 'c5d6db8c336878edbda006335449447e37559e0cd489bea9dfeef009586e7d94', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.spec.js': '31fa032d64948a6b7c70d6ba75a1a0d2f113f657f97c564c34e9e6b2a52b50d7', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue': '1c9484ff3f3b23e5b7da28335eb6036ed2a10f6222f04cfd9ac3cdde4e045048', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRolePermissions.vue': 'f82df805a56c1ac814a32ec687078a2be5fd860651082d653071acf2bbafb06e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue': 'ed8dbc07634e082d1ce6b39d9a73e8a6ea0b29bfaa1e7092b7333f12f8fb4e6b', 'app/javascript/dashboard/routes/index.js': '98c9ed05514291e0f49da5c003b8053bd0561bae4ca7a52a5264bd1f791a8045', 'app/models/account_user.rb': 'ca0b783b11dd44e5954e01b6fcae2389488dae0bc0768223e13ef6d09b78de07', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb': 'aeaa3c23b73a04a3ec262480c0036c7c64da7a3837107bbd8c850fabfa11c127', 'app/policies/contact_policy.rb': 'b8c0b135b9094536160b82125b216e7c147aac6855b04278bf2994f1934fa53e', 'app/policies/jrc_contact_center/module_policy.rb': '2fd3d7a33fdc11ce3c965d917c12e944a4bbb394aaa50f7cdec13b2f8a081fcf', 'app/policies/jrc_customers/directory_policy.rb': '4f59cfaffb848101ee373424d60c5dd5d264bbd58477d1d32573709d0484facd', 'app/policies/jrc_relationship/module_policy.rb': 'bdb9aada00bf29971681c2f41a0f53a49c34c3e5ef8dd2f8047c6646c0614f2e', 'app/services/conversations/inbox_visibility.rb': '57d91830dfa9f56802e00394e7268d102e781ad7e18a7dc63d0df014829c62df', 'app/services/jrc_approvals/authorization.rb': 'aec899a862338862f272a4e576f30935360129fff6882a5e7ed82d36ce79aa98', 'app/services/jrc_contact_center/access_authorization.rb': '8472ec2d99cb6f99f1faafe66ed23855ca58115e6a5b2a29b18c4715ce030fd7', 'app/services/jrc_contact_center/administration.rb': '0fd250c8fe1eb21f99eefe08352cddc2a5fcb6c349e7499e075af5c16792c9c8', 'app/services/jrc_contact_center/desk_directory.rb': '69f579b80c8acc75951c1fd36a302759c184c7830a135972b997ae6c90e0e79a', 'app/services/jrc_contact_center/ivr_draft_access.rb': '2bd2e9ac8d205a17bab92e28dbbb365d8c3929f041bfbb4cacb0481397b9f1d5', 'app/services/jrc_contact_center/module_access.rb': 'ed70d16465cff03346682e9e0179786fa330d15f020b4fa909aa62f6beae7508', 'app/services/jrc_operations/access.rb': 'c6f5d454aab2855a20b27a830fe1b37c676953ca2937b7720659ec87d3202c2f', 'app/services/jrc_operator/access.rb': 'e9ac348687da73d38a72e74ab94c9f38a7061f5400175bf8deac47875108b82e', 'app/services/jrc_projects/authorization.rb': 'b5bbb4dffe24b40bc09483b100df61724345edea0479b068e2361c872d67d52a', 'app/services/jrc_service_desk/operational_context.rb': '4a0383ae50a1519fcec67be378a688def1c56c3b863de71435c864ee0fb1e3d9', 'app/services/pabx/access.rb': 'f29e506c9970ca3ce9ff824910c55a5a1dc8796653cdcd1617d32246b06f6a30', 'app/services/search_service.rb': '4d9d56fa28e2a504e36a689bd607fef9e0e852ce07244c7eea8a6288db8b247f', 'app/views/api/v1/models/_user.json.jbuilder': 'd42ee4fffe85649469d2ed5cf257b081e53ccbf6846682614dac91db7b157778', 'db/migrate/20261219090000_add_jrc_module_limits_to_account_users.rb': 'a8a86cd2f12c72134801d48594392ac135b60a28627cda66b036f3dad32b6493', 'db/schema.rb': '3498580417f8f87ecdf16af5e498558ea4f4e970ad5031674131ded1f4b28c00', 'docs/adr/20261219-control-desk-consulta-administrativa.md': 'ea68191af3b7da3312d7e3a1ed356898896e2122d7ac77d21c6ab1b5966d442c', 'docs/adr/20261219-control-desk-matriz-de-acesso.md': '01053eab73005489a8b8fb598711b1d192c5a949e6259de4ba1f42680c66944a', 'spec/requests/api/v1/accounts/jrc_contact_center/agent_module_access_spec.rb': '58e242949289ef926ce695eb2cab75c08ca808b88e7f0f4343b838bac58d1462', 'spec/requests/api/v1/accounts/jrc_contact_center/desk_read_spec.rb': 'b3478b453c9c9347dcad75f358a74e6c00f364dd30698dc27e7232ee6ad5c9a6'}
    assert git("diff","--no-renames","--name-only","5dea05d1962b5e4d0af927c519d014229a95a410","HEAD").splitlines()==sorted(files)
    assert all(hashlib.sha256((PRODUCT/p).read_bytes()).hexdigest()==sha for p,sha in files.items())
    subprocess.run(["git","merge-base","--is-ancestor","5dea05d1962b5e4d0af927c519d014229a95a410","HEAD"],cwd=PRODUCT,check=True,capture_output=True)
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
