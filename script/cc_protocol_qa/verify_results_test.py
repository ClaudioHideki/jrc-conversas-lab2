"""Hermetic negative tests of evidence requirements, without Rails/browser execution."""
from copy import deepcopy
import unittest
import verify_results as subject

class EvidenceTests(unittest.TestCase):
    def test_exact_four_project_collection(self):
        data = {'suites': [], 'specs': [{'title': subject.TITLE, 'tests': [{'projectName': name} for name in subject.PROJECTS]}]}
        self.assertEqual(subject.chrome(data, collection=True)['collected'], 4)
        for change in ['duplicate', 'missing', 'wrong-title', 'outside-error']:
            bad = deepcopy(data)
            if change == 'duplicate': bad['specs'][0]['tests'][0] = bad['specs'][0]['tests'][1]
            elif change == 'missing': bad['specs'][0]['tests'].pop()
            elif change == 'wrong-title': bad['specs'][0]['title'] = 'unrelated'
            else: bad['errors'] = ['error']
            with self.subTest(change=change), self.assertRaises(AssertionError):
                subject.chrome(bad, collection=True)

    def test_missing_or_failed_rspec_cannot_be_success(self):
        for count in [0, 1, 100]:
            data = {'summary': {'example_count': count}, 'examples': []}
            with self.subTest(count=count), self.assertRaises(AssertionError):
                subject.rails(data, {'examples': []})

    def test_vue_requires_all_110_examples_and_native_file_identities(self):
        counts = {'RecordingTranscript.spec.js': 39, 'RecordingAnalysis.spec.js': 20,
                  'RecordingDetailsDialog.spec.js': 28, 'ScopedNativeRecordingPlayer.spec.js': 23}
        data = {'numTotalTests': 110, 'numPassedTests': 110, 'numFailedTests': 0, 'numPendingTests': 0,
                'testResults': [{'name': name, 'status': 'passed', 'assertionResults': [{'status': 'passed'}] * count}
                                for name, count in counts.items()]}
        self.assertEqual(subject.vue(data)['examples'], 110)
        for field in ['numFailedTests', 'numPendingTests']:
            bad = deepcopy(data); bad[field] = 1
            with self.subTest(field=field), self.assertRaises(AssertionError): subject.vue(bad)
        bad = deepcopy(data); bad['testResults'][0]['name'] = 'unrelated.spec.js'
        with self.assertRaises(AssertionError): subject.vue(bad)

if __name__ == '__main__':
    unittest.main()
