"""Selected public browser regressions for the isolated consolidated preview."""
import json, os, re, subprocess, sys
from pathlib import Path
from native_validation import identity, write, run, PRODUCT, OUT, DB, git

TITLES = [
    "native infrastructure nonroot cannot open infrastructure controls through a forced route",
    "native authenticated navigation honors inherited supervision, denied reports and revocation",
    "linked Customer Master preserves native permissions, persisted values and attendance drafts",
    "linked Customer Master operating records remain visible in their native scope after real UI creation",
    "team roster last eligible withdrawal uses real native review, persistence and scoped audit",
    "Hoya workspace native restores and persists versioned ACW answers in the actual voice workspace",
    "native account speech settings preserve explicit review, current identity and no provider generation",
    "all-scope pause approval native requires both managers, preserves ACW and denies cross-unit decisions"
]
PROJECTS = ['desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark']

def check_report(report):
    from verify_native_evidence import verify_chrome
    inventory = dict(projects=PROJECTS, per_project=len(TITLES), expected_Chrome=32)
    assert verify_chrome(report, inventory) == 32
    def cases(suite):
        for spec in suite.get('specs', []):
            assert spec['file'].endswith('call-center-native.spec.ts')
            for test in spec['tests']:
                yield (spec['title'], test['projectName'])
        for child in suite.get('suites', []):
            yield from cases(child)
    assert set(cases(report)) == {(title, project) for title in TITLES for project in PROJECTS}

def main(phase):
    identity()
    assert os.environ['SOURCE_SHA'] == 'f4bbc75dd8647b509f9e596de409662881a9a3b1'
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
        run("server", ["bash", "-euo", "pipefail", "-c", "bundle exec rails runner script/jrc_call_center_e2e_seed.rb\nbundle exec rails runner script/jrc_call_center_ending_public_queue_control.rb\nJRC_CC_PUBLIC_QUEUE_CONTROL=\"$(cat /tmp/call-center-public-ending-control-path.txt)\"\nexport JRC_CC_PUBLIC_QUEUE_CONTROL\nqueue=\"$(python3 -c 'import json,os; print(json.load(open(os.environ[\"JRC_CC_PUBLIC_QUEUE_CONTROL\"]))[\"queue\"])')\"\nbundle exec ruby spec/integration/jrc_contact_center/owned_public_ending_worker_boot.rb -c 1 -q \"$queue\" > /tmp/call-center-public-ending-worker.private 2>&1 &\necho \"$!\" > /tmp/call-center-public-ending-worker.pid\nbundle exec rails server -c ../infrastructure/script/control_desk_visual/visual_server.ru -b 127.0.0.1 -p 5387 > /tmp/call-center-rails-server.private 2>&1 &\necho \"$!\" > /tmp/call-center-rails.pid\nnode node_modules/vite/bin/vite.js preview --config tests/playwright/fixtures/call-center-native/vite.config.mjs > /tmp/call-center-preview.private 2>&1 &\nfor attempt in $(seq 1 60); do\n  echo \"Synthetic server readiness probe $attempt/60\"\n  if ! kill -0 $(cat /tmp/call-center-rails.pid) || ! kill -0 $(cat /tmp/call-center-public-ending-worker.pid); then break; fi\n  if curl --fail --silent --output /dev/null http://127.0.0.1:5387/app/login && curl --fail --silent --output /dev/null http://127.0.0.1:5386/; then exit 0; fi\n  sleep 2\ndone\nfor f in /tmp/call-center-rails-server.private /tmp/call-center-preview.private /tmp/call-center-public-ending-worker.private; do grep -E 'Error|[.]ru:[0-9]+:|Failed|failed|exiting|cannot load|^Unhandled' $f | cut -c 1-180 | head -n 8 || true; done\necho 'Isolated servers did not become ready; no external fallback permitted'\nexit 1\n"])
    elif phase == 'test':
        run("bootstrap", ["node", "tests/playwright/fixtures/call-center-native/probe.mjs"])
        path=PRODUCT/".codex/call-center-native-e2e/results.json"
        assert not path.exists()
        try:
            run("chrome", ["node", "tests/playwright/node_modules/@playwright/test/cli.js", "test",
                "--config", "tests/playwright/call-center-native.config.ts", "--workers=1", "--retries=0",
                "--grep", "|".join(re.escape(title) for title in TITLES)])
        finally:
            if path.is_file() and not path.is_symlink():
                report=json.loads(path.read_text())
                write("browser-results.json",report)
        check_report(report)
        assert git("status","--porcelain") == ""
        write("browser-summary.json",dict(source_sha=os.environ["SOURCE_SHA"],passed=True,cases=32,projects=PROJECTS))
    else:
        raise ValueError(phase)

if __name__=="__main__":
    try: main(sys.argv[1])
    except Exception as error:
        write("failure.json", {"phase": sys.argv[1], "type": type(error).__name__, "message": str(error)})
        sys.exit(1)

