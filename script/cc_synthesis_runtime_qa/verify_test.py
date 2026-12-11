"""Synthetic helper regression, separate from native Rails examples."""
from copy import deepcopy
import unittest
from verify import EXPECTED,verify
def fixture():
    rows=[{'id':f'{path}[{index}]','file_path':'./'+path,'full_description':f'SYNTHETIC helper {path} {index}',
           'line_number':index+1,'status':'passed'} for path,count in EXPECTED.items() for index in range(count)]
    summary={'example_count':163,'failure_count':0,'pending_count':0,'errors_outside_of_examples_count':0}
    actual={'summary':summary,'examples':rows}
    return actual,deepcopy(actual)
class NativeMetadataEvidenceTests(unittest.TestCase):
    def test_exact_positive_scope(self):
        actual,collected=fixture()
        self.assertEqual(verify(actual,collected)['native_examples'],163)
    def test_wrong_counts(self):
        for count in [0,12,161,162,164]:
            actual,collected=fixture();actual['summary']['example_count']=count
            with self.subTest(count=count),self.assertRaises(AssertionError):verify(actual,collected)
    def test_nonzero_outside_failure_or_pending(self):
        for key in ['failure_count','pending_count','errors_outside_of_examples_count']:
            actual,collected=fixture();actual['summary'][key]=1
            with self.subTest(key=key),self.assertRaises(AssertionError):verify(actual,collected)
    def test_missing_example(self):
        actual,collected=fixture();actual['examples'].pop()
        with self.assertRaises(AssertionError):verify(actual,collected)
    def test_duplicate_identity(self):
        actual,collected=fixture();actual['examples'][-1]=actual['examples'][0]
        with self.assertRaises(AssertionError):verify(actual,collected)
    def test_wrong_file(self):
        actual,collected=fixture();actual['examples'][0]['file_path']='./spec/unreviewed.rb'
        with self.assertRaises(AssertionError):verify(actual,collected)
    def test_wrong_description(self):
        actual,collected=fixture();actual['examples'][0]['full_description']='different'
        with self.assertRaises(AssertionError):verify(actual,collected)
    def test_wrong_line(self):
        actual,collected=fixture();actual['examples'][0]['line_number']=9999
        with self.assertRaises(AssertionError):verify(actual,collected)
    def test_nonpassing_status(self):
        for status in ['failed','pending']:
            actual,collected=fixture();actual['examples'][0]['status']=status
            with self.subTest(status=status),self.assertRaises(AssertionError):verify(actual,collected)
    def test_reordering_is_not_a_different_test(self):
        actual,collected=fixture();actual['examples'].reverse()
        self.assertEqual(verify(actual,collected)['new_native_examples'],51)
if __name__=='__main__':unittest.main()
