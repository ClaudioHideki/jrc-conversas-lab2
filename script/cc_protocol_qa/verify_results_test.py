"""Reject missing, contradictory, duplicate or inherited directed evidence before the expensive runner stages."""
import unittest
from unittest.mock import patch
import verify_results as verifier

def rails():
    rows = []
    for file, count in [('spec/models/jrc_contact_center/team_queue_link_spec.rb', 3),
                        ('spec/requests/api/v1/accounts/jrc_contact_center/team_queue_links_spec.rb', 11)]:
        rows.extend({'id': f'{file}[1:{i}]', 'file_path': './' + file, 'status': 'passed'} for i in range(count))
    return {'summary': {'example_count': 14, 'failure_count': 0, 'pending_count': 0, 'errors_outside_of_examples_count': 0}, 'examples': rows}

def vue():
    return {'numTotalTests': 23, 'numPassedTests': 23, 'numFailedTests': 0, 'numPendingTests': 0,
            'testResults': [{'name': '/synthetic/' + file, 'status': 'passed', 'assertionResults': [
                {'status': 'passed', 'failureMessages': []} for _ in range(count)
            ]} for file, count in [('TeamQueuePolicies.spec.js', 8), ('TeamQueueLinksPanel.spec.js', 15)]]}

def collection():
    return {'errors': [], 'suites': [{'specs': [{'title': verifier.TITLE, 'tests': [
        {'projectName': name} for name in sorted(verifier.PROJECTS)
    ]}]}]}

class DirectedEvidenceTest(unittest.TestCase):
    def check(self, mode, data):
        with patch.object(verifier, 'read', return_value=data):
            return verifier.verify(mode)

    def test_exact_native_examples(self):
        self.assertEqual(self.check('rails', rails())['examples'], 14)

    def test_rejects_each_native_non_success_counter(self):
        for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count']:
            data = rails(); data['summary'][key] = 1
            with self.subTest(key=key), self.assertRaises(AssertionError): self.check('rails', data)

    def test_rejects_zero_and_missing_examples(self):
        for count in [0, 13]:
            data = rails(); data['summary']['example_count'] = count
            data['examples'] = data['examples'][:count]
            with self.subTest(count=count), self.assertRaises(AssertionError): self.check('rails', data)

    def test_rejects_duplicate_native_identity(self):
        data = rails(); data['examples'][1]['id'] = data['examples'][0]['id']
        with self.assertRaises(AssertionError): self.check('rails', data)

    def test_rejects_failed_native_example_despite_successful_summary(self):
        data = rails(); data['examples'][0]['status'] = 'failed'
        with self.assertRaises(AssertionError): self.check('rails', data)

    def test_exact_vue_inventory(self):
        self.assertEqual(self.check('vue', vue())['examples'], 23)

    def test_rejects_previous_vue_inventory(self):
        for count in [17, 22]:
            data = vue(); data['numPassedTests'] = data['numTotalTests'] = count
            with self.subTest(count=count), self.assertRaises(AssertionError): self.check('vue', data)

    def test_rejects_hidden_vue_failure(self):
        data = vue(); data['testResults'][0]['assertionResults'][0]['failureMessages'] = ['synthetic regression']
        with self.assertRaises(AssertionError): self.check('vue', data)

    def test_rejects_duplicate_vue_file(self):
        data = vue(); data['testResults'][1]['name'] = data['testResults'][0]['name']
        with self.assertRaises(AssertionError): self.check('vue', data)

    def test_rejects_missing_vue_assertion(self):
        data = vue(); data['testResults'][0]['assertionResults'].pop()
        with self.assertRaises(AssertionError): self.check('vue', data)

    def test_collects_only_four_expected_modes(self):
        self.assertEqual(self.check('collection', collection())['collected'], 4)

    def test_rejects_duplicate_or_foreign_chrome_identity(self):
        for project in ['desktop-dark', 'unapproved']:
            data = collection(); data['suites'][0]['specs'][0]['tests'][1]['projectName'] = project
            with self.subTest(project=project), self.assertRaises(AssertionError): self.check('collection', data)

    def test_rejects_missing_chrome_mode(self):
        data = collection(); data['suites'][0]['specs'][0]['tests'].pop()
        with self.assertRaises(AssertionError): self.check('collection', data)

    def test_rejects_different_title(self):
        data = collection(); data['suites'][0]['specs'][0]['title'] = 'synthetic unrelated case'
        with self.assertRaises(AssertionError): self.check('collection', data)

    def test_rejects_collection_error(self):
        data = collection(); data['errors'] = ['synthetic missing import']
        with self.assertRaises(AssertionError): self.check('collection', data)

if __name__ == '__main__': unittest.main()
