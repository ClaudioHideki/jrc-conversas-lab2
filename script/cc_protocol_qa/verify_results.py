"""Strict directed evidence for source-bound segment sentiment; no provider homologation claim."""
from collections import Counter
import json
import os
from pathlib import Path
import sys

PROJECTS = {'desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'}
TITLE = 'native human Nico correction preserves immutable source, reviewed conflicts and independent authority'

def read(path):
    return json.loads(Path(path).read_text())

def cases(node):
    for suite in node.get('suites', []):
        yield from cases(suite)
    for spec in node.get('specs', []):
        yield spec

def rails(data, collected):
    summary = data['summary']
    expected = {row['id']: (row['full_description'], row['file_path'], row['line_number']) for row in collected['examples']}
    actual = {row['id']: (row['full_description'], row['file_path'], row['line_number']) for row in data['examples']}
    assert len(expected) == len(collected['examples']) == len(actual) == len(data['examples']) == summary['example_count']
    assert actual == expected and summary['example_count'] > 100
    assert all(summary[key] == 0 for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count'])
    assert all(row['status'] == 'passed' for row in data['examples'])
    counts = Counter(row['file_path'].removeprefix('./') for row in data['examples'])
    assert len(counts) == 15
    assert counts['spec/services/jrc_voice_quality/segment_sentiment_spec.rb'] == 16
    descriptions = '\n'.join(row['full_description'] for row in data['examples'])
    for required in ['withdraws already fetched segment estimates', 'blocks the segment-bearing source',
                     'preserves real timestamps when optional segment estimates', 'uses one existing request and account provider',
                     'keeps the legacy request', 'rejects a changed call or invalid timeline']:
        assert required in descriptions, required
    return {'examples': len(actual), 'files': dict(counts), 'failures': 0, 'pending': 0, 'outside_errors': 0}

def vue(data):
    expected = {'RecordingTranscript.spec.js': 39, 'RecordingAnalysis.spec.js': 20,
                'RecordingDetailsDialog.spec.js': 28, 'ScopedNativeRecordingPlayer.spec.js': 23}
    assert data['numTotalTests'] == data['numPassedTests'] == 110
    assert data['numFailedTests'] == data['numPendingTests'] == 0
    assert len(data['testResults']) == 4
    assert {Path(row['name']).name: len(row['assertionResults']) for row in data['testResults']} == expected
    assert all(row['status'] == 'passed' and not row.get('failureMessage') and all(
        case['status'] == 'passed' and not case.get('failureMessages') for case in row['assertionResults']
    ) for row in data['testResults'])
    return {'examples': 110, 'files': expected, 'failures': 0, 'pending': 0}

def chrome(data, collection=False):
    assert not data.get('errors')
    tests = [(spec, test) for spec in cases(data) for test in spec['tests']]
    assert len(tests) == 4 and {test['projectName'] for _, test in tests} == PROJECTS
    assert all(spec['title'] == TITLE for spec, _ in tests)
    if collection:
        return {'collected': 4, 'projects': sorted(PROJECTS)}
    assert data['stats']['expected'] == 4 and all(data['stats'][key] == 0 for key in ['unexpected', 'flaky', 'skipped'])
    assert all(test['status'] == 'expected' and len(test['results']) == 1 and test['results'][0]['status'] == 'passed'
               and not test['results'][0].get('errors') and test['results'][0].get('retry', 0) == 0 for _, test in tests)
    folder = Path('.codex/call-center-native-e2e')
    receipts = [read(path) for path in folder.glob('*-timed-transcript.json')]
    assert len(receipts) == 4 and {row['project'] for row in receipts} == PROJECTS
    for row in receipts:
        assert row['sha'] == os.environ['GITHUB_SHA'] and row['synthetic'] is True
        assert row['actual_dark_theme'] == row['project'].endswith('dark')
        assert row['actual_duration_seconds'] == 90
        assert row['actual_seek_seconds'] == row['actual_player_progress_seconds'] == 85
        assert row['segment_sentiments'] == [
            {'segment_id': '0', 'sentiment': 'negativo', 'confidence': 'media'},
            {'segment_id': '1', 'sentiment': 'critico', 'confidence': 'baixa'},
        ]
        source = row['segment_sentiment_source']
        assert source['audio_sha256'] == row['audio_sha256']
        assert source['schema_version'] == 1 and source['origin'] == 'analysis_of_transcript_segments'
        assert source['model'] == 'synthetic-segment-response-model'
        assert row['page_errors'] == row['prohibited_requests'] == []
        assert row['external_Nico_homologated'] is row['whole_figure20_accepted'] is False
        for key in ['source_and_audio_hash_match', 'seek_did_not_start_playback_or_bypass_audit',
                    'graphical_point_and_keyboard_seek_verified', 'original_untimed_source_case_retained',
                    'estimates_explicitly_textual_and_independent_of_quality_and_human_review',
                    'negative_and_critical_visually_distinguished', 'reload_withdrew_old_audio_and_requires_rebinding']:
            assert row[key] is True, key
        assert len(row['screenshots']) == 4
        assert all(Path(path).is_file() for path in row['screenshots'])
        untimed = read(folder / (row['project'] + '-transcript-native.json'))
        assert untimed['first']['temporal_alignment'] == 'not_supplied_by_native_source'
        assert 'segment_sentiments' not in untimed['first']
        assert untimed['original_preserved_after_human_review'] and untimed['external_Nico_homologation'] is False
        assert all(item['status'] == 404 for item in untimed['denied'])
    return {'Chrome': 4, 'projects': sorted(PROJECTS), 'external_homologation': False}

def verify(mode):
    if mode == 'rails':
        return rails(read('/tmp/call-center-segment-rspec.json'), read('/tmp/call-center-segment-rspec-collection.json'))
    if mode == 'vue':
        return vue(read('/tmp/call-center-template-vitest.json'))
    if mode == 'collection':
        return chrome(read('/tmp/call-center-template-collection.json'), collection=True)
    assert mode == 'chrome'
    return chrome(read('.codex/call-center-native-e2e/results.json'))

if __name__ == '__main__':
    result = verify(sys.argv[1])
    Path('/tmp/call-center-segment-verified-' + sys.argv[1] + '.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
