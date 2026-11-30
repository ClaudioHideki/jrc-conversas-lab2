"""Lightweight regression for the actual formatter-copy function, without Ruby/CI."""
import ast
import hashlib
import os
import pathlib
import subprocess
from contextlib import contextmanager
import uuid
import unittest
from unittest.mock import patch

source = pathlib.Path(__file__).with_name('jrc_call_center_lint_suggestions.py')
tree = ast.parse(source.read_text())
function = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == 'correct_ruby_copy')
namespace = dict(pathlib=pathlib, hashlib=hashlib, subprocess=subprocess)
exec(compile(ast.Module(body=[function], type_ignores=[]), str(source), 'exec'), namespace)


@contextmanager
def owned_directory():
    root = pathlib.Path(os.environ.get('JRC_CC_LINT_TEST_ROOT', str(source.resolve().parents[1] / '.codex/lint-helper-tests')))
    directory = root / uuid.uuid4().hex
    directory.mkdir(parents=True)
    yield str(directory)


class FormatterCopyTest(unittest.TestCase):
    def test_empty_stdout_still_returns_corrected_copy_and_preserves_original(self):
        previous = pathlib.Path.cwd()
        with owned_directory() as directory:
            os.chdir(directory)
            try:
                original = pathlib.Path('app/example.rb')
                original.parent.mkdir()
                original.write_text('value  = 1\n')

                def formatter(arguments, **options):
                    self.assertNotEqual(pathlib.Path(arguments[4]), original)
                    pathlib.Path(arguments[4]).write_text('value = 1\n')
                    return subprocess.CompletedProcess(arguments, 1, stdout='', stderr='')

                with patch.object(subprocess, 'run', side_effect=formatter):
                    result = namespace['correct_ruby_copy'](str(original), original.read_text(), ['Layout/ExtraSpacing'])
                self.assertEqual(result, 'value = 1\n')
                self.assertEqual(original.read_text(), 'value  = 1\n')
            finally:
                os.chdir(previous)

    def test_native_formatter_failure_is_not_accepted_as_a_suggestion(self):
        previous = pathlib.Path.cwd()
        with owned_directory() as directory:
            os.chdir(directory)
            try:
                with patch.object(subprocess, 'run', return_value=subprocess.CompletedProcess([], 2, stdout='', stderr='')):
                    with self.assertRaisesRegex(RuntimeError, 'Safe RuboCop suggestion failed'):
                        namespace['correct_ruby_copy']('app/example.rb', 'value = 1\n', ['Layout/ExtraSpacing'])
            finally:
                os.chdir(previous)


if __name__ == '__main__':
    unittest.main()
