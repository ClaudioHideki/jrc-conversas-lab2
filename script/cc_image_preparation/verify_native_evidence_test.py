"""Light synthetic verifier tests only, not Rails, browser or image acceptance."""
import copy
import json
from pathlib import Path
import unittest
from unittest.mock import MagicMock, patch

from verify_native_evidence import (
    BRANCH, EvidenceError, REPOSITORY, REPOSITORY_ID, REQUIRED_STEPS, WORKFLOW,
    validate_artifact, validate_run, verify_chrome, verify_native, verify_reports, verify_vue,
)
from verify_native_evidence_bundle import verify_bundle

INVENTORY = json.loads(Path(__file__).with_name('evidence_inventory.json').read_text())
SOURCE = '1' * 40


def native_report(count=1):
    return {'summary': {'example_count': count, 'failure_count': 0, 'pending_count': 0,
                        'errors_outside_of_examples_count': 0},
            'examples': [{'id': f'./spec/synthetic_spec.rb[1:{i}]', 'status': 'passed'} for i in range(count)]}


def vue_report(count=1, files=1):
    rows = [{'name': f'/synthetic/file-{i}.spec.js', 'status': 'passed', 'assertionResults': []} for i in range(files)]
    for i in range(count):
        rows[i % files]['assertionResults'].append({'status': 'passed'})
    return {'numTotalTests': count, 'numPassedTests': count, 'numFailedTests': 0, 'numPendingTests': 0, 'testResults': rows}


def chrome_report():
    suites = [{'specs': [{'id': f'synthetic-spec-{i}', 'file': 'synthetic.spec.ts', 'title': f'SYNTHETIC case {i}',
                         'tests': [{'projectName': project, 'status': 'expected',
                                    'results': [{'status': 'passed', 'errors': []}]}]}
                          for i in range(78)]} for project in INVENTORY['projects']]
    return {'stats': {'expected': 312, 'skipped': 0, 'unexpected': 0, 'flaky': 0}, 'errors': [], 'suites': suites}


def metadata():
    repository = {'id': REPOSITORY_ID, 'full_name': REPOSITORY}
    run = {'id': 1, 'head_sha': SOURCE, 'head_branch': BRANCH, 'path': WORKFLOW, 'event': 'push',
           'run_attempt': 1, 'status': 'completed', 'conclusion': 'success',
           'repository': repository, 'head_repository': repository.copy()}
    job = {'id': 20, 'name': 'native', 'run_id': 1, 'head_sha': SOURCE, 'status': 'completed', 'conclusion': 'success',
           'steps': [{'name': name, 'status': 'completed', 'conclusion': 'success'} for name in REQUIRED_STEPS]}
    return run, [job]


class EvidencePreparationTest(unittest.TestCase):
    def test_full_synthetic_inventory_is_positive_but_does_not_claim_external_homologation(self):
        def reader(name):
            if name in INVENTORY['native_reports']:
                result = native_report(INVENTORY['prepared_expected_quality_counts'].get(name, 1))
            elif name in INVENTORY['Vue_reports']:
                result = vue_report(INVENTORY['prepared_expected_Vue_counts'].get(name, 1), 220 if name == 'call-center-vitest.json' else 1)
            else:
                self.assertEqual(name, 'call-center-native-e2e/results.json')
                result = chrome_report()
            return result, 'synthetic-digest-not-an-artifact-proof'
        proof = verify_reports(reader, INVENTORY)
        self.assertEqual([len(proof['native']), len(proof['Vue']), proof['Chrome']['cases']], [74, 15, 312])
        self.assertTrue(proof['not_external_homologation'])

    def test_native_zero_failures_pending_outside_errors_duplicates_and_partial_cases_are_rejected(self):
        for field in ('failure_count', 'pending_count', 'errors_outside_of_examples_count'):
            report = native_report()
            report['summary'][field] = 1
            with self.subTest(field=field), self.assertRaises(EvidenceError):
                verify_native(report, 'synthetic')
        for report in [native_report(0), {**native_report(2), 'examples': native_report(1)['examples'] * 2}]:
            with self.assertRaises(EvidenceError):
                verify_native(report, 'synthetic')
        report = native_report(2)
        report['examples'].pop()
        with self.assertRaises(EvidenceError):
            verify_native(report, 'synthetic')

    def test_passed_native_case_with_exception_is_rejected(self):
        report = native_report()
        report['examples'][0]['exception'] = {'message': 'SYNTHETIC inconsistent native receipt'}
        with self.assertRaises(EvidenceError):
            verify_native(report, 'synthetic')

    def test_image_inventory_requires_the_extra_timed_fixture_example(self):
        self.assertEqual(INVENTORY['prepared_expected_quality_counts']['call-center-quality-review-preflight.json'], 156)

    def test_complete_native_inventory_requires_the_cumulative_pause_and_segment_examples(self):
        expected = INVENTORY['prepared_expected_quality_counts']['call-center-rspec.json']
        self.assertEqual(expected, 4012)
        for old in [3872, 3955, 4005, 4006]:
            with self.subTest(old=old), self.assertRaises(EvidenceError):
                verify_native(native_report(old), 'call-center-rspec.json', expected)
        self.assertEqual(verify_native(native_report(expected), 'call-center-rspec.json', expected), expected)

    def test_old_processing_coverage_is_not_accepted_as_the_new_increment(self):
        for old, current in [(121, 156), (139, 156), (140, 156), (147, 156), (4, 5)]:
            with self.subTest(old=old), self.assertRaises(EvidenceError):
                verify_native(native_report(old), 'synthetic', current)

    def test_vue_requires_every_case_and_the_same_220_distinct_files(self):
        valid = vue_report(2942, 220)
        self.assertEqual(verify_vue(valid, 'call-center-vitest.json', 2942), 2942)
        with self.assertRaises(EvidenceError):
            verify_vue(vue_report(2942, 211), 'call-center-vitest.json', 2942)
        for change in ('pending', 'missing', 'duplicate_file', 'unapproved_file', 'hidden_failure'):
            report = copy.deepcopy(valid)
            if change == 'pending':
                report['numPendingTests'] = 1
            elif change == 'missing':
                report['testResults'][0]['assertionResults'].pop()
            elif change == 'hidden_failure':
                report['testResults'][0]['assertionResults'][0]['failureMessages'] = ['SYNTHETIC contradictory failure']
            elif change == 'duplicate_file':
                report['testResults'][0]['name'] = report['testResults'][1]['name']
            else:
                report['testResults'][0]['status'] = 'failed'
            with self.subTest(change=change), self.assertRaises(EvidenceError):
                verify_vue(report, 'call-center-vitest.json', 2942)

    def test_old_pre_template_vue_inventory_is_not_accepted_for_this_increment(self):
        for count, files in [(2899, 218), (2842, 214), (2857, 215), (2859, 215), (2860, 215), (2872, 215)]:
            with self.subTest(previous=count), self.assertRaises(EvidenceError):
                verify_vue(vue_report(count, files), 'call-center-vitest.json', 2942)

    def test_prior_308_browser_matrix_is_insufficient_for_the_four_new_speech_cases(self):
        report = chrome_report()
        report['stats']['expected'] = 308
        for suite in report['suites']:
            suite['specs'].pop()
        with self.assertRaises(EvidenceError):
            verify_chrome(report, INVENTORY)

    def test_chrome_partial_matrix_retries_and_outside_errors_are_never_approval(self):
        self.assertEqual(verify_chrome(chrome_report(), INVENTORY), 312)
        for change in ('71_passed', 'skipped', 'outside', 'retry', 'missing', 'wrong_project'):
            report = chrome_report()
            if change == '71_passed':
                report['stats'].update(expected=71, unexpected=1, skipped=236)
            elif change == 'skipped':
                report['stats']['skipped'] = 1
            elif change == 'outside':
                report['errors'].append({'message': 'synthetic infrastructure failure'})
            elif change == 'retry':
                report['suites'][0]['specs'][0]['tests'][0]['results'] *= 2
            elif change == 'missing':
                report['suites'][0]['specs'].pop()
            else:
                report['suites'][0]['specs'][0]['tests'][0]['projectName'] = 'unreviewed'
            with self.subTest(change=change), self.assertRaises(EvidenceError):
                verify_chrome(report, INVENTORY)

    def test_wrong_source_repository_branch_or_inherited_run_is_not_accepted(self):
        run, jobs = metadata()
        validate_run(run, jobs, SOURCE, 1, 2)
        for field, value in [('head_sha', '2' * 40), ('head_branch', 'main'), ('run_attempt', 2),
                             ('conclusion', 'cancelled'), ('event', 'workflow_dispatch'), ('path', 'other.yml')]:
            altered = {**run, field: value}
            with self.subTest(field=field), self.assertRaises(EvidenceError):
                validate_run(altered, jobs, SOURCE, 1, 2)
        with self.assertRaises(EvidenceError):
            validate_run(run, jobs, SOURCE, 1, 1)
        altered = copy.deepcopy(run)
        altered['head_repository']['id'] += 1
        with self.assertRaises(EvidenceError):
            validate_run(altered, jobs, SOURCE, 1, 2)

    def test_duplicate_native_job_or_skipped_required_step_is_rejected(self):
        run, jobs = metadata()
        with self.assertRaises(EvidenceError):
            validate_run(run, jobs * 2, SOURCE, 1, 2)
        jobs[0]['steps'][-2]['conclusion'] = 'skipped'
        with self.assertRaises(EvidenceError):
            validate_run(run, jobs, SOURCE, 1, 2)

    def test_repeated_Chrome_identity_cannot_replace_another_required_case(self):
        report = chrome_report()
        report['suites'][0]['specs'][1] = copy.deepcopy(report['suites'][0]['specs'][0])
        with self.assertRaisesRegex(EvidenceError, 'Duplicate Chrome'):
            verify_chrome(report, INVENTORY)

    def test_remote_artifact_metadata_binds_the_exact_source_and_verified_bytes(self):
        artifact = {'id': 3, 'name': 'call-center-native-' + SOURCE, 'expired': False,
                    'size_in_bytes': 100, 'digest': 'sha256:' + 'a' * 64,
                    'workflow_run': {'id': 1, 'head_sha': SOURCE, 'head_branch': BRANCH,
                                     'repository_id': REPOSITORY_ID, 'head_repository_id': REPOSITORY_ID}}
        validate_artifact(artifact, SOURCE, 1, 3, 'a' * 64, 100)
        for field, value in [('id', 4), ('name', 'other-source'), ('expired', True),
                             ('size_in_bytes', 99), ('digest', 'sha256:' + 'b' * 64)]:
            altered = {**artifact, field: value}
            with self.subTest(field=field), self.assertRaises(EvidenceError):
                validate_artifact(altered, SOURCE, 1, 3, 'a' * 64, 100)
        for field, value in [('id', 2), ('head_sha', '2' * 40), ('head_branch', 'main'),
                             ('repository_id', 1), ('head_repository_id', 1)]:
            altered = copy.deepcopy(artifact)
            altered['workflow_run'][field] = value
            with self.subTest(origin=field), self.assertRaises(EvidenceError):
                validate_artifact(altered, SOURCE, 1, 3, 'a' * 64, 100)

    def test_boolean_counters_do_not_masquerade_as_executed_native_examples(self):
        report = native_report()
        report['summary']['example_count'] = True
        with self.assertRaises(EvidenceError):
            verify_native(report, 'synthetic')
        report = native_report()
        report['summary']['failure_count'] = False
        with self.assertRaises(EvidenceError):
            verify_native(report, 'synthetic')

    def test_bundle_rejects_incomplete_API_pages_before_opening_an_archive(self):
        run, jobs = metadata()
        archive = MagicMock()
        with patch('verify_native_evidence_bundle.VerifiedArchive') as reader:
            with self.assertRaisesRegex(EvidenceError, 'Complete bounded'):
                verify_bundle(run, {'total_count': 2, 'jobs': jobs}, {}, archive,
                              source=SOURCE, native_run=1, current_run=2, artifact_id=3,
                              digest='a' * 64, inventory=INVENTORY)
            reader.assert_not_called()

    def test_bundle_closes_the_verified_archive_and_propagates_a_report_failure(self):
        run, jobs = metadata()
        artifact = {'id': 3, 'name': 'call-center-native-' + SOURCE, 'expired': False,
                    'size_in_bytes': 100, 'digest': 'sha256:' + 'a' * 64,
                    'workflow_run': {'id': 1, 'head_sha': SOURCE, 'head_branch': BRANCH,
                                     'repository_id': REPOSITORY_ID, 'head_repository_id': REPOSITORY_ID}}
        archive = MagicMock()
        archive.stat.return_value.st_size = 100
        with patch('verify_native_evidence_bundle.VerifiedArchive') as reader, \
                patch('verify_native_evidence_bundle.verify_reports', side_effect=EvidenceError('SYNTHETIC missing report')):
            with self.assertRaisesRegex(EvidenceError, 'missing report'):
                verify_bundle(run, {'total_count': 1, 'jobs': jobs}, artifact, archive,
                              source=SOURCE, native_run=1, current_run=2, artifact_id=3,
                              digest='a' * 64, inventory=INVENTORY)
            reader.return_value.close.assert_called_once()

    def test_only_the_known_unexecuted_image_placeholder_may_accompany_a_native_push_run(self):
        run, jobs = metadata()
        placeholder = {'name': 'image_candidate', 'run_id': 1, 'head_sha': SOURCE, 'status': 'completed',
                       'conclusion': 'skipped', 'steps': [], 'runner_id': 0, 'runner_name': None}
        validate_run(run, jobs + [placeholder], SOURCE, 1, 2)
        for field, value in [('name', 'other-job'), ('status', 'queued'), ('conclusion', 'success'),
                             ('run_id', 2), ('head_sha', '2' * 40), ('runner_id', 10), ('runner_name', 'assigned'),
                             ('steps', [{'name': 'executed unexpectedly'}])]:
            with self.subTest(field=field), self.assertRaises(EvidenceError):
                validate_run(run, jobs + [{**placeholder, field: value}], SOURCE, 1, 2)

    def test_job_order_cannot_replace_native_identity_or_count_a_skipped_image_as_approval(self):
        run, jobs = metadata()
        placeholder = {'id': 21, 'name': 'image_candidate', 'run_id': 1, 'head_sha': SOURCE, 'status': 'completed',
                       'conclusion': 'skipped', 'steps': [], 'runner_id': 0, 'runner_name': None}
        artifact = {'id': 3, 'name': 'call-center-native-' + SOURCE, 'expired': False,
                    'size_in_bytes': 100, 'digest': 'sha256:' + 'a' * 64,
                    'workflow_run': {'id': 1, 'head_sha': SOURCE, 'head_branch': BRANCH,
                                     'repository_id': REPOSITORY_ID, 'head_repository_id': REPOSITORY_ID}}
        archive = MagicMock()
        archive.stat.return_value.st_size = 100
        with patch('verify_native_evidence_bundle.VerifiedArchive'), \
                patch('verify_native_evidence_bundle.verify_reports', return_value={'synthetic_tool_test_only': True}):
            proof = verify_bundle(run, {'total_count': 2, 'jobs': [placeholder, *jobs]}, artifact, archive,
                                  source=SOURCE, native_run=1, current_run=2, artifact_id=3,
                                  digest='a' * 64, inventory=INVENTORY)
        self.assertEqual(proof['native_job'], 20)
        self.assertEqual(proof['non_native_conditional_jobs'], [
            {'id': 21, 'name': 'image_candidate', 'conclusion': 'skipped', 'counted_as_approval': False}
        ])


if __name__ == '__main__':
    unittest.main()
