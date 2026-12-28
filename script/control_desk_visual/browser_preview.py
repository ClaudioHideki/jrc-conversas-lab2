"""Selected public browser regressions for the isolated consolidated preview."""
import json, os, re, subprocess, sys
from pathlib import Path
from native_validation import identity, write, run, PRODUCT, OUT, DB, git

INVENTORY={'native infrastructure nonroot cannot open infrastructure controls through a forced route': 'call-center-native.spec.ts', 'native authenticated navigation honors inherited supervision, denied reports and revocation': 'call-center-native.spec.ts', 'linked Customer Master preserves native permissions, persisted values and attendance drafts': 'call-center-native.spec.ts', 'linked Customer Master operating records remain visible in their native scope after real UI creation': 'call-center-native.spec.ts', 'team roster last eligible withdrawal uses real native review, persistence and scoped audit': 'call-center-native.spec.ts', 'Hoya workspace native restores and persists versioned ACW answers in the actual voice workspace': 'call-center-native.spec.ts', 'native account speech settings preserve explicit review, current identity and no provider generation': 'call-center-native.spec.ts', 'all-scope pause approval native requires both managers, preserves ACW and denies cross-unit decisions': 'call-center-native.spec.ts', 'native infrastructure root navigation loads the existing settings without provider actions': 'call-center-native.spec.ts', 'native access user eligibility, real pagination, denial and persistence': 'call-center-native.spec.ts', 'queue membership popup distinguishes supervision from participation and persists deactivation': 'call-center-native.spec.ts', 'configuration audit filters pagination details history and verified export use real records': 'call-center-native.spec.ts', 'local pause catalog editor persists HH:MM, pagination, explicit policy and reviewed conflicts': 'call-center-native.spec.ts', 'institutional audio folders native unit organization persists, paginates and rejects stale reviews': 'call-center-native.spec.ts', 'scoped ACW native popup persists queue rules blocks conflicts and keeps scoped viewers denied': 'call-center-native.spec.ts', 'versioned ending automation native editor persists reviewed private rules and denies stale or unauthorized changes without executing destinations': 'call-center-native.spec.ts', 'native recording policy draft retains current unit authority, reviewed persistence and response-loss recovery without provider application': 'call-center-recordings-native.spec.ts'}
BLOCKED=['native own-extension recordings require current scoped authority and play actual isolated bytes', 'native human Nico correction preserves immutable source, reviewed conflicts and independent authority', 'native recording destinations persist authorized tasks tickets and customer navigation through existing forms', 'native whole-period sentiment filters reuse real recording scopes, pagination, details and current profiles']
TITLES=list(INVENTORY)
PROJECTS = ['desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark']

def check_report(report):
    from verify_native_evidence import verify_chrome
    inventory = dict(projects=PROJECTS, per_project=len(TITLES), expected_Chrome=68)
    assert verify_chrome(report, inventory) == 68
    def cases(suite):
        for spec in suite.get('specs', []):
            assert Path(spec["file"]).name==INVENTORY[spec["title"]]
            for test in spec['tests']:
                yield (spec['title'], test['projectName'])
        for child in suite.get('suites', []):
            yield from cases(child)
    assert set(cases(report)) == {(title, project) for title in TITLES for project in PROJECTS}

def main(phase):
    identity()
    assert os.environ['SOURCE_SHA'] == '8a7ef0447249b83e42f4047aeb838e361e3b70d8'
    assert os.environ['GITHUB_REF_NAME'] == 'codex/control-desk-visual-browser-ci-20261217'
    sys.path.insert(0, str(PRODUCT/'script/cc_image_preparation'))
    if phase == 'prepare':
        run("load", ["bundle", "exec", "rails", "db:create", "db:schema:load"],
            env_extra={"SCHEMA":str(PRODUCT/"db/schema.rb")})
        run("idempotent", ["bundle", "exec", "rails", "db:migrate"])
        run("frontend", ["node", "script/jrc_vite_build.mjs", "build", "--mode", "production", "--config", "tests/playwright/fixtures/call-center-native/vite.config.mjs"],
            env_extra={"JRC_VITE_BUILD_HEAP_MIB":"6144"})
        run("playwright", ["pnpm", "--dir", "tests/playwright", "install", "--frozen-lockfile", "--ignore-scripts"])
        run("version", ["google-chrome", "--version"])
    elif phase == 'serve':
        assert git("rev-parse","HEAD:script/jrc_call_center_recordings_seed.rb")=="62146cd30ef1a1bac8ff4dc9e3cbd8338563a46b"
        assert os.environ["GITHUB_REF_NAME"] not in ("codex/call-center-control-desk-20261116","codex/control-desk-homologacao-20261202")
        write("restricted-browser.json",dict(titles=BLOCKED,projects=PROJECTS,blocked=16,passed=0,fixture_blob="62146cd30ef1a1bac8ff4dc9e3cbd8338563a46b",reason="recording fixture branch restriction"))
        seed=Path(os.environ["RUNNER_TEMP"])/"owned_layout_seed.rb"
        with seed.open("x") as stream: stream.write("# Preserve the original LAB2 restrictions and native seed. Add only public synthetic accounts.\nraise unless ENV.fetch('SOURCE_SHA') == '8a7ef0447249b83e42f4047aeb838e361e3b70d8' && ENV.fetch('GITHUB_SHA') == ENV.fetch('SOURCE_SHA')\nraise unless ENV.fetch('GITHUB_REF_NAME') == 'codex/control-desk-visual-browser-ci-20261217'\nraise unless ENV.fetch('JRC_CC_VISUAL_JOURNEYS') == 'true'\nraise unless ENV.fetch('GITHUB_REPOSITORY') == 'ClaudioHideki/jrc-conversas-lab2'\nraise unless ENV.fetch('GITHUB_EVENT_NAME') == 'workflow_dispatch' && ENV.fetch('GITHUB_RUN_ATTEMPT') == '1'\npath = '/tmp/call-center-e2e-session.private'\nraise if File.exist?(path) || File.symlink?(path)\nload Rails.root.join('script/jrc_call_center_e2e_seed.rb').to_s\nraise unless File.file?(path) && File.owned?(path) && !File.symlink?(path) && (File.stat(path).mode & 0o077).zero?\ndata = JSON.parse(File.binread(path))\nprofiles = data.fetch('pause_targets')\nraise unless profiles.keys.sort == %w[desktop-dark desktop-light mobile-dark mobile-light]\nrequired = %w[editor audio_folders acw ending_automations ending_service_desk]\nmore = JrcContactCenter::SyntheticPauseSeed.call(projects: profiles.keys, scenarios: required)\nprofiles.each do |name, target|\n  raise unless (target.keys & required).empty? && more.fetch(name).keys.sort == required.sort\n  target.merge!(more.fetch(name))\nend\nFile.write(path, data.to_json, perm: 0o600)\n")
        run("owned-seed",["bundle","exec","rails","runner",str(seed)])
        run("server", ["bash", "-euo", "pipefail", "-c", "bundle exec rails runner script/jrc_call_center_ending_public_queue_control.rb\nJRC_CC_PUBLIC_QUEUE_CONTROL=\"$(cat /tmp/call-center-public-ending-control-path.txt)\"\nexport JRC_CC_PUBLIC_QUEUE_CONTROL\nqueue=\"$(python3 -c 'import json,os; print(json.load(open(os.environ[\"JRC_CC_PUBLIC_QUEUE_CONTROL\"]))[\"queue\"])')\"\nbundle exec ruby spec/integration/jrc_contact_center/owned_public_ending_worker_boot.rb -c 1 -q \"$queue\" > /tmp/call-center-public-ending-worker.private 2>&1 &\necho \"$!\" > /tmp/call-center-public-ending-worker.pid\nbundle exec rails server -c ../infrastructure/script/control_desk_visual/visual_server.ru -b 127.0.0.1 -p 5387 > /tmp/call-center-rails-server.private 2>&1 &\necho \"$!\" > /tmp/call-center-rails.pid\nnode node_modules/vite/bin/vite.js preview --config tests/playwright/fixtures/call-center-native/vite.config.mjs > /tmp/call-center-preview.private 2>&1 &\nfor attempt in $(seq 1 60); do\n  echo \"Synthetic server readiness probe $attempt/60\"\n  if ! kill -0 $(cat /tmp/call-center-rails.pid) || ! kill -0 $(cat /tmp/call-center-public-ending-worker.pid); then break; fi\n  if curl --fail --silent --output /dev/null http://127.0.0.1:5387/app/login && curl --fail --silent --output /dev/null http://127.0.0.1:5386/; then exit 0; fi\n  sleep 2\ndone\nfor f in /tmp/call-center-rails-server.private /tmp/call-center-preview.private /tmp/call-center-public-ending-worker.private; do grep -E 'Error|[.]ru:[0-9]+:|Failed|failed|exiting|cannot load|^Unhandled' $f | cut -c 1-180 | head -n 8 || true; done\necho 'Isolated servers did not become ready; no external fallback permitted'\nexit 1\n"])
    elif phase == 'test':
        # Keep the original fixture pinned. Extend its check on this authorized administrator only.
        fixture = PRODUCT / 'tests/playwright/fixtures/call-center-native/probe.mjs'
        assert git('hash-object', str(fixture)) == '7fa17fccb63f506aecc822c0c73148ec43dbb2ae'
        code = fixture.read_text()
        assert code.count("report.cards === 15 &&") == code.count("  report.passed =") == 1
        code = code.replace("report.cards === 15 &&", "report.cards === 16 && report.agentDialog &&")
        code = code.replace("  report.passed =", '  const priorKeys = \'numbers extensions queues ivr hours audio pauses closures distribution permissions recordings pabx approvals general integrations\'.split(\' \').sort();\n  const keys = await page.locator(\'[data-card]\').evaluateAll(nodes => nodes.map(n => n.getAttribute(\'data-card\')));\n  report.legacyCards = keys.filter(k => k !== \'agents\').sort();\n  if (JSON.stringify(report.legacyCards) !== JSON.stringify(priorKeys) || report.legacyCards.length !== 15 || keys.filter(k => k === \'agents\').length !== 1) throw new Error(\'Unexpected authorized catalog\');\n  await page.locator(\'a[data-card="agents"]\').click({timeout: 15000});\n  const unit = page.locator(\'[data-agent-unit]\');\n  await unit.waitFor({state:\'visible\', timeout:15000});\n  if (!(await unit.inputValue())) await unit.selectOption({index:1},{timeout:10000});\n  await page.locator(\'[data-agent-new]\').click({timeout:15000});\n  await page.locator(\'dialog[open] [data-agent-user]\').waitFor({state:\'visible\',timeout:10000});\n  report.agentDialog = true;\n' + "  report.passed =")
        extended = fixture.with_name('probe-with-agent.mjs')
        with extended.open('x') as stream: stream.write(code)
        try:
            run("bootstrap", ["node", str(extended)])
        finally:
            extended.unlink()

        path=PRODUCT/".codex/call-center-native-e2e/results.json"
        assert not path.exists()
        # Two UI locators changed with the queues workspace. Pin the original test sources,
        # adapt only the two labels in the disposable checkout, restore the exact blobs on exit.
        queue_tests = PRODUCT / 'tests/playwright/tests/e2e/ui'
        locators = [
            ('call-center-pabx-readiness-native.mjs','824924156ed5ed1491eba5b1ac3244e887ba729d',
             "page.locator('[data-administration-section] h2')).toHaveText(\n    'Filas'",
             "page.locator('[data-control-desk] h1')).toHaveText('Filas e Equipes');\n  await expect(page.locator('[data-queue-desk] nav button[aria-pressed=true]')).toHaveText(\n    'Filas'"),
            ('call-center-queue-membership-native.mjs','4f522356e662ff04b2803729553eb3431986e3de',
             "page.getByRole('button', { name: 'Participantes', exact: true })",
             "page.locator('[data-queue-desk] nav').getByRole('button', { name: 'Vínculos', exact: true })")
        ]
        saved = {}
        try:
            for name, sha, old, new in locators:
                target = queue_tests / name
                assert git('hash-object',str(target)) == sha and target.read_text().count(old) == 1
                saved[target] = target.read_bytes()
                target.write_text(target.read_text().replace(old,new))
            run("chrome", ["node", "tests/playwright/node_modules/@playwright/test/cli.js", "test",
                "--config", "tests/playwright/call-center-native.config.ts", "--workers=1", "--retries=0",
                "--grep", "|".join(re.escape(title) for title in TITLES)])
        finally:
            for target, raw in saved.items():
                target.write_bytes(raw)
            assert not git('diff','--name-only','HEAD','--','tests/playwright/tests/e2e/ui')
            if path.is_file() and not path.is_symlink():
                report=json.loads(path.read_text())
                write("browser-results.json",report)
                # Preserve only synthetic desktop frames in the restricted diagnostic package.
                budget=38*1024**2
                for image in sorted(path.parent.glob("desktop-light-*.png")):
                    if not re.fullmatch("desktop-light-[A-Za-z0-9_-]{1,100}[.]png",image.name): continue
                    assert image.parent.resolve()==path.parent and not image.is_symlink() and image.is_file()
                    if image.stat().st_size>min(budget,4*1024**2): continue
                    payload=image.read_bytes()
                    assert payload.startswith(b"\x89PNG\r\n\x1a\n")
                    budget-=len(payload)
                    with (OUT/image.name).open("xb") as stream: stream.write(payload)
        check_report(report)
        assert git("status","--porcelain") == ""
        write("browser-summary.json",dict(source_sha=os.environ["SOURCE_SHA"],passed=True,cases=68,projects=PROJECTS))
    else:
        raise ValueError(phase)

if __name__=="__main__":
    try: main(sys.argv[1])
    except Exception as error:
        write("failure.json", {"phase": sys.argv[1], "type": type(error).__name__, "message": str(error)})
        sys.exit(1)

