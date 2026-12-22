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
    assert git("rev-parse","HEAD")=="023fdafd65b589dc370a577404c5f55f563eb35e"
    production="f4bbc75dd8647b509f9e596de409662881a9a3b1"
    assert git("rev-list","-n","1","--parents","HEAD").split()==["023fdafd65b589dc370a577404c5f55f563eb35e","7dd3fe12a637777366a0ed7d9cfdeb1e94b274e5"]
    assert git("rev-parse","7dd3fe12a637777366a0ed7d9cfdeb1e94b274e5^")=="5cf64c321a3459b0ba939a5c55a77df9c46a953f"
    brd_changes={'ROADMAP.md': '13027bc55521ab9540a75970400ac474a722c772165b038a5290724181ca081c', 'TASKS.md': 'a4e3a74d182a70249e5e6c8632551a537e645f8f79cab6303679d3af554c7a0f', 'app/controllers/api/v1/accounts/jrc_contact_center/ivr_drafts_controller.rb': '10738220b72221910290ccabc96e515fe89b11699dc74db9ba791d47b0f524f6', 'app/javascript/dashboard/api/jrcContactCenter.js': '7ccac686bf2574c45f00318a00943a2ad676a36049289d2728f73e872f325874', 'app/javascript/dashboard/i18n/locale/en/calls.json': '8311cfcad57987debaed1e1e57d0d4f3c0f61abff605a5d6ef04a6bf3ef42c17', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': 'e3598e8e6f3ff515d07b4b7c86c3cf2f2bc87e759adc1fd5c3dbeab204548567', 'app/javascript/dashboard/i18n/locale/pt_BR/calls.json': '6a00dfa373b218b81452aa0344895e21e32cbfd6d1ff70ad230d77d09406c2cd', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js': '00db9d36a0540518d6a659d1b5e35558cc1ecc1ca1d5dafcb917490ee3c98d58', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue': '37ed4ba2c610f79b0d8daa73514f6c88477c5e8387e276985629162c78bf55bd', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.spec.js': '5cf6b97a0e00b75b4c96e32545397ec19b78128ed936066009dabf2750504015', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.vue': '0aec3db535402f7c90cc41cbec1009ccfa5e696abae782415671243da02669ce', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrDraftEditor.vue': 'd5c52e3d4b6d07452eb755922f341c6ede4c91b50b81a1a933b14b12bcbb80dd', 'app/javascript/dashboard/routes/dashboard/jrcFlows/FlowsWorkspace.vue': 'bd610dbe2ceebc064947e51b696af153eb19c7562a9673b1719714e40723896f', 'app/javascript/dashboard/routes/dashboard/jrcFlows/NativeFlowModule.vue': 'c85c6494e6d53165760d58268824ed7def79b8686fecdda025e8da991a453721', 'app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/FlowsWorkspace.spec.js': 'b567da898bad56dbeccfb063d2727cd37bf30d77911483a40a9bfd7f9cd3138b', 'app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/UnifiedFlow.spec.js': 'de4e41812e7c82774351a302bb680d2e5d27c3f7b4df8e6885e4ebe47253bd30', 'app/javascript/dashboard/routes/dashboard/jrcFlows/nativeEditorBuild.js': 'a1c0c63f004e72af1bf2bf342386b459364f2f2ba20110253f005239f0696bab', 'app/javascript/dashboard/routes/dashboard/jrcFlows/workspace.en.json': 'c17163b5bbb009e902c6e7e011c6769ca2c8089dc499a9c4c92ba9541bc95252', 'app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.vue': 'eee48b83394c16fa7ece255962f8cc7da4d1ec0f73c99eb707a3923f6e97dd04', 'app/services/jrc_contact_center/brd_flow_plan.rb': '9ab90641486ce12eed02302c812e1c90a2d4f8f0435473f469bf0a021b165dab', 'app/services/jrc_contact_center/ivr_queue_dispatch.rb': '3207064907be9c794fee695134ac4d7b12d77aba629f5207b5dc13948348ad68', 'app/services/pabx/brd_inventory.rb': '473a5d1bed1bb9c9219384e3f60ec32a7a3544867fd3627649e36b09080cd363', 'config/routes/jrc_contact_center.rb': '5d3cddd3d58b46c03f98a0fc5c244fc7e060d65bd3f72ec24e4adc4e674e3861', 'docs/adr/20261222-control-desk-brd.md': '909da2168636aba24e05bbca2e804eba8edc25ea6d5429dc1dc73562f2aba7dc', 'public/jrc-flow-editor/EDITOR-BUILD-MANIFEST.json': '0b3d04a1abd08e05218fc001b63e9e8ec8b288deac2e64db8e7c28c78b2512af', 'public/jrc-flow-editor/THIRD_PARTY_NOTICES.txt': '455c8eb16f91453e9afafe34904d4be48f1ccaefb2441ec90f15049ad8256124', 'public/jrc-flow-editor/editor.css': '6d12e25fe86f1753213f908cb7c753fb200492c9f930f3214a6ae048392727fa', 'public/jrc-flow-editor/editor.js': '6053bbfb8b20ca51ebda02eb767cab208dea7693896cd42bc176add0639f0756', 'public/jrc-flow-editor/editor.js.LEGAL.txt': '168d9769bf2a0138c0a57d454766587805f337e01601f20b47471819bcbb602f', 'script/brd_flow_lab.rb': '05d214c22d9ef0665bfa80c84a0f1c53da1b9b490b4d6177b620a3147d40c9b5', 'spec/requests/api/v1/accounts/jrc_contact_center/ivr_drafts_spec.rb': '4024f1d85ac3194e1aa4423034c475c36272bc51f0009a2ebafc268858b495df'}
    assert git("diff","--no-renames","--name-only","7dd3fe12a637777366a0ed7d9cfdeb1e94b274e5","023fdafd65b589dc370a577404c5f55f563eb35e").splitlines()==sorted(brd_changes)
    assert all(hashlib.sha256((PRODUCT/p).read_bytes()).hexdigest()==sha for p,sha in brd_changes.items())
    assert git("rev-parse","5cf64c321a3459b0ba939a5c55a77df9c46a953f^")==production
    shared={'app/javascript/dashboard/components-next/sidebar/Sidebar.vue': '2bd93741113aad91a90a4eaed108f335cda88557ff9015806ea8294353cf56b4', 'app/javascript/dashboard/components-next/layout/JrcTopBar.vue': 'e19bba52cf1b1be2fe15b167349a1d3085293045dd04011bc69863b101b3d042'}
    assert git("diff","--name-only",production,"023fdafd65b589dc370a577404c5f55f563eb35e","--",*shared)==""
    assert all(hashlib.sha256((PRODUCT/p).read_bytes()).hexdigest()==sha for p,sha in shared.items())
    layout={'TASKS.md': 'a4e3a74d182a70249e5e6c8632551a537e645f8f79cab6303679d3af554c7a0f', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': 'e3598e8e6f3ff515d07b4b7c86c3cf2f2bc87e759adc1fd5c3dbeab204548567', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue': '5483acea753a1d059efaa95ccd3406ead4db102c1ad223061267ec13c0c49370', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AcwRulesEditor.vue': 'dbecbb54567ffe6a334550badb0944707448b37e3a55df30da6053a489c29747', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationPendingAlerts.vue': 'fbd669e5460ea3d7a382a875cce95852b1abeb6572d032ae4d7badbf8243ee5b', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue': '37ed4ba2c610f79b0d8daa73514f6c88477c5e8387e276985629162c78bf55bd', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue': '1afd1a6ec36f825c0cf56696c9c6ffaffbeab167ae0e32ce83c73da11ff1a727', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioAssetLibrary.vue': 'd789557b56245282e60c9b354c127551d46fec24e12a664ee93b8fec73101c70', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioFolderLibrary.vue': 'c61f20876c06393a95b57bdaffbf3b8e370ad4384703a36d222ef9fd42cb662f', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioSynthesisDraft.vue': 'bdf12e118d7cf4c2b8fd728849cfdd6ba9f1d24c526e0b0dbf8858b5d74b4b8f', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue': 'dfaa73e00bba01c7f72489709415005f4ba5c1c9b20937cb117c4a20cf5116d1', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ConfigurationAuditPage.vue': 'e1dda088f030ae9fa44163526e01c5426a5137a4f124cb499ac7ef1c528e3746', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ControlDeskSummary.vue': 'e4873552ad2dce04bdcda1351454a14dc59875dbeca7b8b5016338394603fc57', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/EndingAutomationEditor.vue': 'd279bc22adcda6bae8b20c70b8c5ff2e657660a017e7b64e5c6f55de53789bdf', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseCatalogEditor.vue': 'b80b838addf5a2d0ac23104ac69809b84f160d7ffd6c5d674a8d15682eb52e99', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseOperationalWorkspace.vue': '6bd7db6798366aed9cff85fe07b321004ff61a2f80bf4a08e3eae5c7bdfdc204', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QualityReviewDialog.vue': 'f8a7ecb954d37765cdae583dcff5bdbd2b5b3aba19db51ae3a41a6bcf161306c', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecentConfigurationActivity.vue': 'ce9e64ccfb3202c75253f115b2400af0f389a257234b6722725c20e0efdcb067', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingDetailsDialog.vue': '64f095937b2f7002783de6503f2786c3aa5219b981038515fe6ca2d124d47755', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.vue': '7e8327b3897d6ca15dbfd2b99b27d7d23620659372cd6d563183f26938ab48da', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueueLinksPanel.vue': 'ab62a117abd5369b96c77ec5fa110908c93575e6c4ab40ef7552b1da9a08424e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/controlDeskView.js': '9eef048fb16668e44cfb3de73dc53b69962c26bc036351e756dd46b8835b5d5a', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue': '7736d05ee8590e0f2e89a0443817fc548fe72d1de70ad68e6c8d27bad1e98bb6', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxNativePage.vue': '5341ae0487a9f80047de14a8e515522feb9df4639e1b29d25d1b2bd832d478b7', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/RecordingsPage.vue': '87ebe56334bcd69b1fdaae291066c7f436e1ec6db430e918c9e59132bdb785f8', 'tests/playwright/tests/e2e/ui/call-center-native.spec.ts': '54e146a133d0caecdf50c6bb8b4230b43e42cab9d2d597cdbaa97f818933a8bb', 'ROADMAP.md': '13027bc55521ab9540a75970400ac474a722c772165b038a5290724181ca081c', 'app/controllers/api/v1/accounts/jrc_contact_center/ivr_drafts_controller.rb': '10738220b72221910290ccabc96e515fe89b11699dc74db9ba791d47b0f524f6', 'app/javascript/dashboard/api/jrcContactCenter.js': '7ccac686bf2574c45f00318a00943a2ad676a36049289d2728f73e872f325874', 'app/javascript/dashboard/i18n/locale/en/calls.json': '8311cfcad57987debaed1e1e57d0d4f3c0f61abff605a5d6ef04a6bf3ef42c17', 'app/javascript/dashboard/i18n/locale/pt_BR/calls.json': '6a00dfa373b218b81452aa0344895e21e32cbfd6d1ff70ad230d77d09406c2cd', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js': '00db9d36a0540518d6a659d1b5e35558cc1ecc1ca1d5dafcb917490ee3c98d58', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.spec.js': '5cf6b97a0e00b75b4c96e32545397ec19b78128ed936066009dabf2750504015', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.vue': '0aec3db535402f7c90cc41cbec1009ccfa5e696abae782415671243da02669ce', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrDraftEditor.vue': 'd5c52e3d4b6d07452eb755922f341c6ede4c91b50b81a1a933b14b12bcbb80dd', 'app/javascript/dashboard/routes/dashboard/jrcFlows/FlowsWorkspace.vue': 'bd610dbe2ceebc064947e51b696af153eb19c7562a9673b1719714e40723896f', 'app/javascript/dashboard/routes/dashboard/jrcFlows/NativeFlowModule.vue': 'c85c6494e6d53165760d58268824ed7def79b8686fecdda025e8da991a453721', 'app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/FlowsWorkspace.spec.js': 'b567da898bad56dbeccfb063d2727cd37bf30d77911483a40a9bfd7f9cd3138b', 'app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/UnifiedFlow.spec.js': 'de4e41812e7c82774351a302bb680d2e5d27c3f7b4df8e6885e4ebe47253bd30', 'app/javascript/dashboard/routes/dashboard/jrcFlows/nativeEditorBuild.js': 'a1c0c63f004e72af1bf2bf342386b459364f2f2ba20110253f005239f0696bab', 'app/javascript/dashboard/routes/dashboard/jrcFlows/workspace.en.json': 'c17163b5bbb009e902c6e7e011c6769ca2c8089dc499a9c4c92ba9541bc95252', 'app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.vue': 'eee48b83394c16fa7ece255962f8cc7da4d1ec0f73c99eb707a3923f6e97dd04', 'app/services/jrc_contact_center/brd_flow_plan.rb': '9ab90641486ce12eed02302c812e1c90a2d4f8f0435473f469bf0a021b165dab', 'app/services/jrc_contact_center/ivr_queue_dispatch.rb': '3207064907be9c794fee695134ac4d7b12d77aba629f5207b5dc13948348ad68', 'app/services/pabx/brd_inventory.rb': '473a5d1bed1bb9c9219384e3f60ec32a7a3544867fd3627649e36b09080cd363', 'config/routes/jrc_contact_center.rb': '5d3cddd3d58b46c03f98a0fc5c244fc7e060d65bd3f72ec24e4adc4e674e3861', 'docs/adr/20261222-control-desk-brd.md': '909da2168636aba24e05bbca2e804eba8edc25ea6d5429dc1dc73562f2aba7dc', 'public/jrc-flow-editor/EDITOR-BUILD-MANIFEST.json': '0b3d04a1abd08e05218fc001b63e9e8ec8b288deac2e64db8e7c28c78b2512af', 'public/jrc-flow-editor/THIRD_PARTY_NOTICES.txt': '455c8eb16f91453e9afafe34904d4be48f1ccaefb2441ec90f15049ad8256124', 'public/jrc-flow-editor/editor.css': '6d12e25fe86f1753213f908cb7c753fb200492c9f930f3214a6ae048392727fa', 'public/jrc-flow-editor/editor.js': '6053bbfb8b20ca51ebda02eb767cab208dea7693896cd42bc176add0639f0756', 'public/jrc-flow-editor/editor.js.LEGAL.txt': '168d9769bf2a0138c0a57d454766587805f337e01601f20b47471819bcbb602f', 'script/brd_flow_lab.rb': '05d214c22d9ef0665bfa80c84a0f1c53da1b9b490b4d6177b620a3147d40c9b5', 'spec/requests/api/v1/accounts/jrc_contact_center/ivr_drafts_spec.rb': '4024f1d85ac3194e1aa4423034c475c36272bc51f0009a2ebafc268858b495df'}
    assert git("diff","--no-renames","--name-only",production,"HEAD").splitlines()==sorted(layout)
    assert all(hashlib.sha256((PRODUCT/p).read_bytes()).hexdigest()==sha for p,sha in layout.items())
    files={'ROADMAP.md': '13027bc55521ab9540a75970400ac474a722c772165b038a5290724181ca081c', 'TASKS.md': 'a4e3a74d182a70249e5e6c8632551a537e645f8f79cab6303679d3af554c7a0f', 'app/controllers/api/v1/accounts/base_controller.rb': 'ec974a3d6427fa527085689661d729e3b6a176a88a95ca9a2cc39670f04ddb5c', 'app/controllers/api/v1/accounts/jrc_contact_center/access_authorizations_controller.rb': 'c2ef0338c979c82d0b8f05ea6d52a48dddaffc84bb9bfcc017a90068442e2e9c', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb': '67fecb598b63c4006f42da2e9b9284151e0b65335e9b823cbff71b27e4d223a9', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue': '2bd93741113aad91a90a4eaed108f335cda88557ff9015806ea8294353cf56b4', 'app/javascript/dashboard/helper/agentModuleAccess.js': '1138d5a97dddd1d6eebd181093d639118c09534289ba7eef2bde0521ca287697', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': 'e3598e8e6f3ff515d07b4b7c86c3cf2f2bc87e759adc1fd5c3dbeab204548567', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js': '00db9d36a0540518d6a659d1b5e35558cc1ecc1ca1d5dafcb917490ee3c98d58', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue': '37ed4ba2c610f79b0d8daa73514f6c88477c5e8387e276985629162c78bf55bd', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue': '1afd1a6ec36f825c0cf56696c9c6ffaffbeab167ae0e32ce83c73da11ff1a727', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.spec.js': '31fa032d64948a6b7c70d6ba75a1a0d2f113f657f97c564c34e9e6b2a52b50d7', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue': 'dfaa73e00bba01c7f72489709415005f4ba5c1c9b20937cb117c4a20cf5116d1', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRolePermissions.vue': 'f82df805a56c1ac814a32ec687078a2be5fd860651082d653071acf2bbafb06e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue': '7736d05ee8590e0f2e89a0443817fc548fe72d1de70ad68e6c8d27bad1e98bb6', 'app/javascript/dashboard/routes/index.js': '13c370b8cbffa34b3f91e50226aa7fbdfec318f4c68bac1a88c7995fe4270de0', 'app/models/account_user.rb': 'ca0b783b11dd44e5954e01b6fcae2389488dae0bc0768223e13ef6d09b78de07', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb': 'aeaa3c23b73a04a3ec262480c0036c7c64da7a3837107bbd8c850fabfa11c127', 'app/policies/contact_policy.rb': 'b8c0b135b9094536160b82125b216e7c147aac6855b04278bf2994f1934fa53e', 'app/policies/jrc_contact_center/module_policy.rb': '2fd3d7a33fdc11ce3c965d917c12e944a4bbb394aaa50f7cdec13b2f8a081fcf', 'app/policies/jrc_customers/directory_policy.rb': '4f59cfaffb848101ee373424d60c5dd5d264bbd58477d1d32573709d0484facd', 'app/policies/jrc_relationship/module_policy.rb': 'bdb9aada00bf29971681c2f41a0f53a49c34c3e5ef8dd2f8047c6646c0614f2e', 'app/services/conversations/inbox_visibility.rb': '57d91830dfa9f56802e00394e7268d102e781ad7e18a7dc63d0df014829c62df', 'app/services/jrc_approvals/authorization.rb': 'aec899a862338862f272a4e576f30935360129fff6882a5e7ed82d36ce79aa98', 'app/services/jrc_contact_center/access_authorization.rb': '8472ec2d99cb6f99f1faafe66ed23855ca58115e6a5b2a29b18c4715ce030fd7', 'app/services/jrc_contact_center/administration.rb': '0fd250c8fe1eb21f99eefe08352cddc2a5fcb6c349e7499e075af5c16792c9c8', 'app/services/jrc_contact_center/desk_directory.rb': '69f579b80c8acc75951c1fd36a302759c184c7830a135972b997ae6c90e0e79a', 'app/services/jrc_contact_center/ivr_draft_access.rb': '2bd2e9ac8d205a17bab92e28dbbb365d8c3929f041bfbb4cacb0481397b9f1d5', 'app/services/jrc_contact_center/module_access.rb': 'a827ac4fbe71e8d7abd7bb9fee25b7c7c3a0ae81942cf7fbdd1bf7b50c29b0e2', 'app/services/jrc_operations/access.rb': 'c6f5d454aab2855a20b27a830fe1b37c676953ca2937b7720659ec87d3202c2f', 'app/services/jrc_operator/access.rb': 'e9ac348687da73d38a72e74ab94c9f38a7061f5400175bf8deac47875108b82e', 'app/services/jrc_projects/authorization.rb': 'b5bbb4dffe24b40bc09483b100df61724345edea0479b068e2361c872d67d52a', 'app/services/jrc_service_desk/operational_context.rb': '4a0383ae50a1519fcec67be378a688def1c56c3b863de71435c864ee0fb1e3d9', 'app/services/pabx/access.rb': 'f29e506c9970ca3ce9ff824910c55a5a1dc8796653cdcd1617d32246b06f6a30', 'app/services/search_service.rb': '4d9d56fa28e2a504e36a689bd607fef9e0e852ce07244c7eea8a6288db8b247f', 'app/views/api/v1/models/_user.json.jbuilder': 'd42ee4fffe85649469d2ed5cf257b081e53ccbf6846682614dac91db7b157778', 'db/migrate/20261219090000_add_jrc_module_limits_to_account_users.rb': 'a8a86cd2f12c72134801d48594392ac135b60a28627cda66b036f3dad32b6493', 'db/schema.rb': '3498580417f8f87ecdf16af5e498558ea4f4e970ad5031674131ded1f4b28c00', 'docs/adr/20261219-control-desk-consulta-administrativa.md': 'ea68191af3b7da3312d7e3a1ed356898896e2122d7ac77d21c6ab1b5966d442c', 'docs/adr/20261219-control-desk-matriz-de-acesso.md': '01053eab73005489a8b8fb598711b1d192c5a949e6259de4ba1f42680c66944a', 'spec/requests/api/v1/accounts/jrc_contact_center/agent_module_access_spec.rb': '9d869af0c40f00642d99eacbce40651d66cc6f298ee45e039f02244d51a83710', 'spec/requests/api/v1/accounts/jrc_contact_center/desk_read_spec.rb': 'b3478b453c9c9347dcad75f358a74e6c00f364dd30698dc27e7232ee6ad5c9a6', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue': '5483acea753a1d059efaa95ccd3406ead4db102c1ad223061267ec13c0c49370', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AcwRulesEditor.vue': 'dbecbb54567ffe6a334550badb0944707448b37e3a55df30da6053a489c29747', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationPendingAlerts.vue': 'fbd669e5460ea3d7a382a875cce95852b1abeb6572d032ae4d7badbf8243ee5b', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioAssetLibrary.vue': 'd789557b56245282e60c9b354c127551d46fec24e12a664ee93b8fec73101c70', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioFolderLibrary.vue': 'c61f20876c06393a95b57bdaffbf3b8e370ad4384703a36d222ef9fd42cb662f', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AudioSynthesisDraft.vue': 'bdf12e118d7cf4c2b8fd728849cfdd6ba9f1d24c526e0b0dbf8858b5d74b4b8f', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ConfigurationAuditPage.vue': 'e1dda088f030ae9fa44163526e01c5426a5137a4f124cb499ac7ef1c528e3746', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/ControlDeskSummary.vue': 'e4873552ad2dce04bdcda1351454a14dc59875dbeca7b8b5016338394603fc57', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/EndingAutomationEditor.vue': 'd279bc22adcda6bae8b20c70b8c5ff2e657660a017e7b64e5c6f55de53789bdf', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseCatalogEditor.vue': 'b80b838addf5a2d0ac23104ac69809b84f160d7ffd6c5d674a8d15682eb52e99', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PauseOperationalWorkspace.vue': '6bd7db6798366aed9cff85fe07b321004ff61a2f80bf4a08e3eae5c7bdfdc204', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/QualityReviewDialog.vue': 'f8a7ecb954d37765cdae583dcff5bdbd2b5b3aba19db51ae3a41a6bcf161306c', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecentConfigurationActivity.vue': 'ce9e64ccfb3202c75253f115b2400af0f389a257234b6722725c20e0efdcb067', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingDetailsDialog.vue': '64f095937b2f7002783de6503f2786c3aa5219b981038515fe6ca2d124d47755', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.vue': '7e8327b3897d6ca15dbfd2b99b27d7d23620659372cd6d563183f26938ab48da', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueueLinksPanel.vue': 'ab62a117abd5369b96c77ec5fa110908c93575e6c4ab40ef7552b1da9a08424e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/controlDeskView.js': '9eef048fb16668e44cfb3de73dc53b69962c26bc036351e756dd46b8835b5d5a', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxNativePage.vue': '5341ae0487a9f80047de14a8e515522feb9df4639e1b29d25d1b2bd832d478b7', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/RecordingsPage.vue': '87ebe56334bcd69b1fdaae291066c7f436e1ec6db430e918c9e59132bdb785f8', 'tests/playwright/tests/e2e/ui/call-center-native.spec.ts': '54e146a133d0caecdf50c6bb8b4230b43e42cab9d2d597cdbaa97f818933a8bb', 'app/controllers/api/v1/accounts/jrc_contact_center/ivr_drafts_controller.rb': '10738220b72221910290ccabc96e515fe89b11699dc74db9ba791d47b0f524f6', 'app/javascript/dashboard/api/jrcContactCenter.js': '7ccac686bf2574c45f00318a00943a2ad676a36049289d2728f73e872f325874', 'app/javascript/dashboard/i18n/locale/en/calls.json': '8311cfcad57987debaed1e1e57d0d4f3c0f61abff605a5d6ef04a6bf3ef42c17', 'app/javascript/dashboard/i18n/locale/pt_BR/calls.json': '6a00dfa373b218b81452aa0344895e21e32cbfd6d1ff70ad230d77d09406c2cd', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.spec.js': '5cf6b97a0e00b75b4c96e32545397ec19b78128ed936066009dabf2750504015', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/BrdFlowPanel.vue': '0aec3db535402f7c90cc41cbec1009ccfa5e696abae782415671243da02669ce', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/IvrDraftEditor.vue': 'd5c52e3d4b6d07452eb755922f341c6ede4c91b50b81a1a933b14b12bcbb80dd', 'app/javascript/dashboard/routes/dashboard/jrcFlows/FlowsWorkspace.vue': 'bd610dbe2ceebc064947e51b696af153eb19c7562a9673b1719714e40723896f', 'app/javascript/dashboard/routes/dashboard/jrcFlows/NativeFlowModule.vue': 'c85c6494e6d53165760d58268824ed7def79b8686fecdda025e8da991a453721', 'app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/FlowsWorkspace.spec.js': 'b567da898bad56dbeccfb063d2727cd37bf30d77911483a40a9bfd7f9cd3138b', 'app/javascript/dashboard/routes/dashboard/jrcFlows/__tests__/UnifiedFlow.spec.js': 'de4e41812e7c82774351a302bb680d2e5d27c3f7b4df8e6885e4ebe47253bd30', 'app/javascript/dashboard/routes/dashboard/jrcFlows/nativeEditorBuild.js': 'a1c0c63f004e72af1bf2bf342386b459364f2f2ba20110253f005239f0696bab', 'app/javascript/dashboard/routes/dashboard/jrcFlows/workspace.en.json': 'c17163b5bbb009e902c6e7e011c6769ca2c8089dc499a9c4c92ba9541bc95252', 'app/javascript/dashboard/routes/dashboard/webphone/PabxSettingsPanel.vue': 'eee48b83394c16fa7ece255962f8cc7da4d1ec0f73c99eb707a3923f6e97dd04', 'app/services/jrc_contact_center/brd_flow_plan.rb': '9ab90641486ce12eed02302c812e1c90a2d4f8f0435473f469bf0a021b165dab', 'app/services/jrc_contact_center/ivr_queue_dispatch.rb': '3207064907be9c794fee695134ac4d7b12d77aba629f5207b5dc13948348ad68', 'app/services/pabx/brd_inventory.rb': '473a5d1bed1bb9c9219384e3f60ec32a7a3544867fd3627649e36b09080cd363', 'config/routes/jrc_contact_center.rb': '5d3cddd3d58b46c03f98a0fc5c244fc7e060d65bd3f72ec24e4adc4e674e3861', 'docs/adr/20261222-control-desk-brd.md': '909da2168636aba24e05bbca2e804eba8edc25ea6d5429dc1dc73562f2aba7dc', 'public/jrc-flow-editor/EDITOR-BUILD-MANIFEST.json': '0b3d04a1abd08e05218fc001b63e9e8ec8b288deac2e64db8e7c28c78b2512af', 'public/jrc-flow-editor/THIRD_PARTY_NOTICES.txt': '455c8eb16f91453e9afafe34904d4be48f1ccaefb2441ec90f15049ad8256124', 'public/jrc-flow-editor/editor.css': '6d12e25fe86f1753213f908cb7c753fb200492c9f930f3214a6ae048392727fa', 'public/jrc-flow-editor/editor.js': '6053bbfb8b20ca51ebda02eb767cab208dea7693896cd42bc176add0639f0756', 'public/jrc-flow-editor/editor.js.LEGAL.txt': '168d9769bf2a0138c0a57d454766587805f337e01601f20b47471819bcbb602f', 'script/brd_flow_lab.rb': '05d214c22d9ef0665bfa80c84a0f1c53da1b9b490b4d6177b620a3147d40c9b5', 'spec/requests/api/v1/accounts/jrc_contact_center/ivr_drafts_spec.rb': '4024f1d85ac3194e1aa4423034c475c36272bc51f0009a2ebafc268858b495df'}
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
