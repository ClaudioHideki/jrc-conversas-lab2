"""Require the complete directed native/Vue/Chrome inventory, positive examples and no unverified result."""
import collections
import json
import os
from pathlib import Path
import sys

ROOT = Path(os.environ.get('JRC_QA_REPORT_ROOT', '/'))
def report(path):
    return json.loads((ROOT / path.lstrip('/')).read_text())

def verify(mode):
    if mode == 'rails':
        data = report('/tmp/call-center-template-rspec.json')
        summary = data['summary']
        assert summary['example_count'] == len(data['examples']) > 0
        assert summary['failure_count'] == summary['pending_count'] == summary['errors_outside_of_examples_count'] == 0
        assert all(row['status'] == 'passed' for row in data['examples'])
        expected = {
            'spec/requests/api/v1/accounts/jrc_contact_center/ivr_drafts_spec.rb': 30,
            'spec/requests/api/v1/accounts/jrc_contact_center/ivr_calendar_routing_spec.rb': 38,
            'spec/services/jrc_contact_center/ivr_graph_schema_validate_spec.rb': 49,
            'spec/services/jrc_contact_center/ivr_simulator_spec.rb': 15,
        }
        files = collections.Counter(row['file_path'].removeprefix('./') for row in data['examples'])
        assert files == expected and summary['example_count'] == 132
        assert len({row['id'] for row in data['examples']}) == 132
        return {'examples': summary['example_count'], 'files': dict(files), 'failures': 0, 'pending': 0, 'outside_errors': 0}
    if mode == 'concurrency':
        data = report('/tmp/call-center-template-concurrency-rspec.json')
        summary = data['summary']
        assert summary['example_count'] == len(data['examples']) == 5
        assert summary['failure_count'] == summary['pending_count'] == summary['errors_outside_of_examples_count'] == 0
        assert all(row['status'] == 'passed' and row['file_path'].removeprefix('./') ==
                   'spec/requests/api/v1/accounts/jrc_contact_center/ivr_draft_concurrency_spec.rb' for row in data['examples'])
        return {'examples': 5, 'real_concurrency': True, 'failures': 0, 'pending': 0, 'outside_errors': 0}
    if mode == 'pause':
        data = report('/tmp/call-center-pause-policy-rspec.json')
        summary = data['summary']
        assert summary['example_count'] == len(data['examples']) == 42
        assert summary['failure_count'] == summary['pending_count'] == summary['errors_outside_of_examples_count'] == 0
        assert all(row['status'] == 'passed' for row in data['examples'])
        assert collections.Counter(row['file_path'].removeprefix('./') for row in data['examples']) == {
            'spec/services/jrc_contact_center/pause_catalog_spec.rb': 28,
            'spec/requests/api/v1/accounts/jrc_contact_center/pause_catalog_spec.rb': 14,
        }
        return {'examples': 42, 'new_policy_examples': 5, 'failures': 0, 'pending': 0, 'outside_errors': 0}
    if mode == 'vue':
        data = report('/tmp/call-center-template-vitest.json')
        assert data['numTotalTests'] == data['numPassedTests'] == 154
        assert data['numFailedTests'] == data['numPendingTests'] == 0
        expected = {'IvrFlowEditor.spec.js', 'ivrTemplates.spec.js', 'useIvrDraftEditor.spec.js', 'IvrDraftWorkspace.spec.js', 'IvrCalendarFlow.spec.js', 'RecordingDetailsDialog.spec.js', 'ScopedNativeRecordingPlayer.spec.js', 'RecordingTranscript.spec.js', 'PauseCatalogEditor.spec.js', 'RecordingAnalysis.spec.js'}
        assert {Path(suite['name']).name for suite in data['testResults']} == expected
        counts = {'IvrFlowEditor.spec.js': 5, 'ivrTemplates.spec.js': 5, 'useIvrDraftEditor.spec.js': 13,
                  'IvrDraftWorkspace.spec.js': 2, 'IvrCalendarFlow.spec.js': 10,
                  'RecordingDetailsDialog.spec.js': 28, 'ScopedNativeRecordingPlayer.spec.js': 23, 'RecordingTranscript.spec.js': 27, 'PauseCatalogEditor.spec.js': 21, 'RecordingAnalysis.spec.js': 20}
        assert {Path(suite['name']).name: len(suite['assertionResults']) for suite in data['testResults']} == counts
        assert all(suite['status'] == 'passed' and suite['assertionResults'] and all(
            row['status'] == 'passed' and not row.get('failureMessages') for row in suite['assertionResults']
        ) for suite in data['testResults'])
        titles = [row['fullName'] for suite in data['testResults'] for row in suite['assertionResults']]
        assert any('offers templates only for an explicitly new empty draft' in title for title in titles)
        assert any('does not offer replacement models' in title for title in titles)
        assert any('does not apply a model while the native editor is locked' in title for title in titles)
        assert sum('creates an editable ' in title for title in titles) == 3
        return {'examples': data['numTotalTests'], 'files': sorted(expected), 'failures': 0, 'pending': 0}
    if mode == 'collection':
        data = report('/tmp/call-center-template-collection.json')
        assert not data.get('errors')
        expected_titles = {
            'local IVR real editor persists, simulates, imports and exports immutable revisions',
            'local IVR scoped records and forced URLs obey corporate coverage and fresh eligibility',
            'local IVR pagination, URL filters and stale editor preserve the reviewed draft',
            'native own-extension recordings require current scoped authority and play actual isolated bytes',
            'native human Nico correction preserves immutable source, reviewed conflicts and independent authority',
            'local pause catalog editor persists HH:MM, pagination, explicit policy and reviewed conflicts',
        }
        projects = {'desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'}
        identities = []
        def collect(suite):
            for spec in suite.get('specs', []):
                for test in spec['tests']:
                    identities.append((spec['title'], test['projectName']))
            for child in suite.get('suites', []):
                collect(child)
        collect(data)
        assert len(identities) == len(set(identities)) == 24
        assert set(identities) == {(title, project) for title in expected_titles for project in projects}
        return {'collected': 24, 'identities': sorted(identities), 'executed': False}
    assert mode == 'chrome'
    data = report('/product/.codex/call-center-native-e2e/results.json')
    assert data['stats']['expected'] == 24
    assert data['stats']['unexpected'] == data['stats']['skipped'] == data['stats']['flaky'] == 0
    assert not data.get('errors')
    cases = []
    def walk(suite):
        for spec in suite.get('specs', []):
            assert spec['ok']
            for test in spec['tests']:
                assert test['status'] == 'expected' and len(test['results']) == 1
                result = test['results'][0]
                assert result['status'] == 'passed' and not result.get('errors') and result.get('retry', 0) == 0
                cases.append((spec['title'], test['projectName']))
        for child in suite.get('suites', []):
            walk(child)
    walk(data)
    titles = {
        'local IVR real editor persists, simulates, imports and exports immutable revisions',
        'local IVR scoped records and forced URLs obey corporate coverage and fresh eligibility',
        'local IVR pagination, URL filters and stale editor preserve the reviewed draft',
        'native own-extension recordings require current scoped authority and play actual isolated bytes',
            'native human Nico correction preserves immutable source, reviewed conflicts and independent authority',
            'local pause catalog editor persists HH:MM, pagination, explicit policy and reviewed conflicts',
    }
    projects = {'desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'}
    assert len(cases) == len(set(cases)) == 24 and set(cases) == {(title, project) for title in titles for project in projects}
    for project in projects:
        path = f'/product/.codex/call-center-native-e2e/{project}-ivr-template-native.json'
        proof = report(path)
        assert proof['synthetic'] and proof['native_persistence_verified'] and proof['missing_authorized_queue_rejected']
        assert proof['native_filter_reopened_template_verified']
        assert proof['provider_applied'] is False and proof['revision'] == 1
        seek = report(f'/product/.codex/call-center-native-e2e/{project}-recording-relative-seek.json')
        assert seek['synthetic'] and seek['decoded_duration_seconds'] == 3 and seek['download_allowed'] is False
        assert seek['relative_seeks'] == [
            {'control': 'rewind', 'seconds': 0, 'new_playback_requests': 0},
            {'control': 'forward', 'seconds': 3, 'new_playback_requests': 0},
        ]
        timed = report(f'/product/.codex/call-center-native-e2e/{project}-timed-transcript.json')
        assert timed['synthetic'] and timed['source_and_audio_hash_match']
        assert timed['actual_duration_seconds'] == 90 and timed['actual_seek_seconds'] == timed['actual_player_progress_seconds'] == 85
        assert timed['graphical_timeline_uses_only_authorized_source_timestamps'] and timed['graphical_point_and_keyboard_seek_verified']
        assert timed['no_per_segment_sentiment_invented'] and timed['seek_did_not_start_playback_or_bypass_audit']
        assert timed['page_errors'] == timed['prohibited_requests'] == [] and timed['external_Nico_homologated'] is False
        pause = report(f'/product/.codex/call-center-native-e2e/{project}-pause-catalog-literal-completion.json')
        assert pause['synthetic'] and pause['real_native_persistence_and_reopen']
        assert pause['creation']['remunerated'] is True and pause['afterCancel']['remunerated'] is True
        assert pause['explicit_remuneration_saved_and_cancellation_preserved'] and pause['legacy_reasons_without_remuneration_preserved']
        assert pause['canceledWrites'] == [] and pause['external_PABX_or_legal_policy_homologation'] is False
        quality = report(f'/product/.codex/call-center-native-e2e/{project}-quality-review-native.json')
        provenance = quality['nativeTabReceipt']['original_analysis_provenance']
        original = quality['native']['actual_native_revisions'][0]
        assert provenance['source_id'] == original['original']['id']
        assert provenance['source_state'] == original['original'].get('status')
        assert provenance['source_sha256'] == original['source_sha256']
        assert provenance['native_GET_and_read_only_UI_match'] is provenance['human_revision_not_used_as_original_version'] is True
        for suffix in ['ivr-templates', 'ivr-template-persisted']:
            assert (ROOT / f'product/.codex/call-center-native-e2e/{project}-{suffix}.png').stat().st_size > 1000
    return {'examples': 24, 'identities': sorted(cases), 'external_homologation': False}

if __name__ == '__main__':
    mode = sys.argv[1]
    # In the first job the browser output is in the product workspace; the independent reader uses an archive root.
    if mode == 'chrome' and not os.environ.get('JRC_QA_REPORT_ROOT'):
        workspace = Path(os.environ['JRC_QA_PRODUCT'])
        # No copy: report() maps the known product prefix directly to its owned workspace.
        original_report = report
        def report(path):
            if path.startswith('/product/'):
                return json.loads((workspace / path.removeprefix('/product/')).read_text())
            return original_report(path)
        ROOT = workspace.parent
    result = verify(mode)
    print(json.dumps(result, sort_keys=True))
    Path(f'/tmp/call-center-template-{mode}-verified.json').write_text(json.dumps(result, indent=2) + '\n')
