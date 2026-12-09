"""Validate a finite reviewed overlay on the unchanged approved product, before and after directed QA."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

BASE = '3c25e85dbfcf5f9647621e4d3efae7dc0ec8ecf6'
root = Path(os.environ['JRC_QA_PRODUCT']).resolve()
infra = Path(os.environ['JRC_QA_INFRASTRUCTURE']).resolve()
manifest = json.loads((infra / 'script/cc_protocol_qa/overlay.json').read_text())
assert manifest['product_sha'] == BASE == os.environ['PRODUCT_SHA']
assert subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip() == BASE
assert len(manifest['files']) == 49
apply = sys.argv[1:] == ['--apply']
assert sys.argv[1:] in ([], ['--apply'])
assert not subprocess.check_output(['git', 'diff', '--name-only', '--cached'], cwd=root, text=True).strip()
if apply:
    assert not subprocess.check_output(['git', 'status', '--porcelain'], cwd=root, text=True).strip()
for relative, row in manifest['files'].items():
    path = Path(relative)
    assert not path.is_absolute() and '..' not in path.parts and relative in manifest['files']
    assert relative.startswith(('app/javascript/', 'tests/playwright/')) or relative in ['.github/scripts/jrc_ci_apt_setup.sh', '.github/scripts/jrc_ci_apt_setup_test.py', '.github/scripts/jrc_ci_ubuntu_sources.py', 'app/controllers/api/v1/accounts/jrc_contact_center/quality_reviews_controller.rb', 'app/services/jrc_contact_center/pause_reason_definition.rb', 'app/services/jrc_voice_quality/openai_client.rb', 'app/services/jrc_voice_quality/processor.rb', 'app/services/jrc_voice_quality/segment_sentiment.rb', 'app/services/jrc_voice_quality/transcription_timing.rb', 'script/jrc_call_center_e2e_seed.rb', 'script/jrc_ci_ubuntu_sources_test.py', 'spec/integration/jrc_contact_center/owned_quality_source.rb', 'spec/requests/api/v1/accounts/jrc_contact_center/pause_catalog_spec.rb', 'spec/requests/api/v1/accounts/jrc_contact_center/recording_transcripts_spec.rb', 'spec/services/jrc_contact_center/pause_catalog_spec.rb', 'spec/services/jrc_contact_center/synthetic_recorded_call_quality_spec.rb', 'spec/services/jrc_voice_quality/openai_client_spec.rb', 'spec/services/jrc_voice_quality/processor_spec.rb', 'spec/services/jrc_voice_quality/segment_sentiment_spec.rb', 'spec/services/jrc_voice_quality/transcription_timing_spec.rb']
    target = root / path
    source = infra / path
    content = source.read_bytes()
    assert hashlib.sha256(content).hexdigest() == row['candidate_sha256'], relative
    if apply:
        prior = target.read_bytes() if target.exists() else None
        assert (hashlib.sha256(prior).hexdigest() if prior is not None else None) == row['base_sha256'], relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(content)
    assert hashlib.sha256(target.read_bytes()).hexdigest() == row['candidate_sha256'], relative
changed = set(subprocess.check_output(['git', 'diff', '--name-only'], cwd=root, text=True).splitlines())
changed.update(subprocess.check_output(['git', 'ls-files', '--others', '--exclude-standard'], cwd=root, text=True).splitlines())
assert changed == set(manifest['files']), sorted(changed)
proof = {'product_sha': BASE, 'infrastructure_sha': os.environ['INFRASTRUCTURE_SHA'],
         'manifest_sha256': hashlib.sha256((infra / 'script/cc_protocol_qa/overlay.json').read_bytes()).hexdigest(),
         'files': manifest['files'], 'only_declared_overlay_present': True, 'whole_product_accepted': False}
Path('/tmp/call-center-template-overlay-proof.json').write_text(json.dumps(proof, indent=2) + '\n')
print(json.dumps({'immutable_base': BASE, 'declared_files': len(changed), 'applied': apply}))
