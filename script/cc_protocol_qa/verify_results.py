"""Require exact native evidence for the bounded linked-team navigation increment."""
from collections import Counter
import json
import os
from pathlib import Path
import sys

PROJECTS = {'desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'}
TITLE = 'native team popup and member editor persist without granting queue participation'
ROOT = Path(os.environ.get('JRC_QA_REPORT_ROOT', '/'))
def read(path):
    return json.loads((ROOT / path.lstrip('/')).read_text())

def cases(node):
    for suite in node.get('suites', []):
        yield from cases(suite)
    for spec in node.get('specs', []):
        yield spec

def verify(mode):
    if mode == 'rails':
        data = read('/tmp/call-center-team-navigation-rspec.json')
        assert data['summary']['example_count'] == len(data['examples']) == 14
        assert all(data['summary'][key] == 0 for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count'])
        assert all(row['status'] == 'passed' for row in data['examples'])
        assert Counter(row['file_path'].removeprefix('./') for row in data['examples']) == {
            'spec/models/jrc_contact_center/team_queue_link_spec.rb': 3,
            'spec/requests/api/v1/accounts/jrc_contact_center/team_queue_links_spec.rb': 11,
        }
        assert len({row['id'] for row in data['examples']}) == 14
        return {'examples': 14, 'native_PostgreSQL': True, 'failures': 0, 'pending': 0, 'outside_errors': 0}
    if mode == 'vue':
        data = read('/tmp/call-center-template-vitest.json')
        assert data['numTotalTests'] == data['numPassedTests'] == 23
        assert data['numFailedTests'] == data['numPendingTests'] == 0
        expected = {'TeamQueuePolicies.spec.js': 8, 'TeamQueueLinksPanel.spec.js': 15}
        assert len(data['testResults']) == 2
        assert {Path(row['name']).name: len(row['assertionResults']) for row in data['testResults']} == expected
        assert all(row['status'] == 'passed' and not row.get('failureMessage') and all(
            case['status'] == 'passed' and not case.get('failureMessages') for case in row['assertionResults']
        ) for row in data['testResults'])
        return {'examples': 23, 'files': expected, 'failures': 0, 'pending': 0}
    if mode in {'collection', 'chrome'}:
        path = '/tmp/call-center-template-collection.json' if mode == 'collection' else '/.codex/call-center-native-e2e/results.json'
        if mode == 'chrome':
            data = json.loads(Path('.codex/call-center-native-e2e/results.json').read_text())
        else:
            data = read(path)
        assert not data.get('errors')
        specs = list(cases(data))
        tests = [(spec, test) for spec in specs for test in spec['tests']]
        assert len(tests) == 4 and {test['projectName'] for _, test in tests} == PROJECTS
        assert all(spec['title'] == TITLE for spec, _ in tests)
        if mode == 'collection':
            return {'collected': 4, 'projects': sorted(PROJECTS), 'title': TITLE}
        assert data['stats']['expected'] == 4 and all(data['stats'][key] == 0 for key in ['unexpected', 'flaky', 'skipped'])
        assert all(test['status'] == 'expected' and len(test['results']) == 1 and test['results'][0]['status'] == 'passed'
                   and not test['results'][0].get('errors') and test['results'][0].get('retry', 0) == 0 for _, test in tests)
        receipts = [json.loads(path.read_text()) for path in Path('.codex/call-center-native-e2e').glob('*-team-queue-native-management.json')]
        assert len(receipts) == 4 and {row['project'] for row in receipts} == PROJECTS
        for row in receipts:
            assert row['sha'] == os.environ['GITHUB_SHA'] and row['synthetic'] is True
            assert all(row[key].isdigit() for key in ['account_id', 'team_id', 'queue_id', 'unit_id'])
            assert row['destination_path'] == f"/app/accounts/{row['account_id']}/contact-center/control-desk/queues"
            assert row['route_query']['queues_tab'] == 'queues' and row['route_query']['queues_q'] == row['queue_name']
            assert row['route_query']['queues_page'] == '1' and 'queues_status' not in row['route_query']
            assert row['route_query']['teams_q'] == row['team_return_context_preserved'] and row['team_return_context_preserved']
            assert row['native_list_GET_status'] == 200 and row['native_queue_editor_opened'] is True
            assert row['unscoped_team_link_rejected_status'] == 422 and row['unscoped_team_link_reason'] == 'ineligible_team_queue'
            coverage = row['explicit_fixture_coverage']
            assert coverage['scope'] == 'BUSINESS_UNIT' and str(coverage['team_id']) == row['team_id']
            assert str(coverage['account_id']) == row['account_id'] and str(coverage['business_unit_id']).isdigit()
            assert type(row['queue_membership_count_before']) is int and row['queue_membership_count_before'] == row['queue_membership_count_after']
            assert row['actual_dark_theme'] == row['project'].endswith('dark')
            assert row['horizontal_overflow'] is row['external_PABX_homologated'] is False
            for suffix in ['team-queue-distribution-source', 'team-queue-distribution-native-management']:
                assert Path(f".codex/call-center-native-e2e/{row['project']}-{suffix}.png").is_file()
        return {'native_Chrome': 4, 'projects': sorted(PROJECTS), 'failures': 0, 'pending': 0, 'whole_product_accepted': False}
    raise AssertionError(mode)

if __name__ == '__main__':
    result = verify(sys.argv[1])
    Path('/tmp/call-center-team-navigation-verified-' + sys.argv[1] + '.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
