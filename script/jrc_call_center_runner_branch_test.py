"""Exercise the actual pure runner guard without loading credentials or starting CI tools."""
import ast
from pathlib import Path
import re
import unittest

source = Path(__file__).with_name('jrc_call_center_lint_reference.py')
tree = ast.parse(source.read_text())
function = next(row for row in tree.body if isinstance(row, ast.FunctionDef) and row.name == 'require_runner')
namespace = {'re': re}
exec(compile(ast.Module(body=[function], type_ignores=[]), str(source), 'exec'), namespace)
require_runner = namespace['require_runner']


class RunnerBranchTest(unittest.TestCase):
    def setUp(self):
        self.environment = {'GITHUB_ACTIONS': 'true', 'RUNNER_ENVIRONMENT': 'github-hosted',
                            'GITHUB_REPOSITORY': 'ClaudioHideki/jrc-conversas-lab2', 'RAILS_ENV': 'test',
                            'GITHUB_REF_NAME': 'codex/call-center-control-desk-20261116', 'GITHUB_SHA': 'a' * 40}

    def test_both_exact_authorized_branches(self):
        for branch in ['codex/call-center-control-desk-20261116', 'codex/control-desk-homologacao-20261202']:
            with self.subTest(branch=branch):
                require_runner({**self.environment, 'GITHUB_REF_NAME': branch})

    def test_unknown_and_missing_branch_still_rejected(self):
        for branch in ['', 'main', 'codex/control-desk-homologacao-unapproved', None]:
            with self.subTest(branch=branch), self.assertRaises(RuntimeError):
                require_runner({**self.environment, 'GITHUB_REF_NAME': branch})

    def test_all_other_runner_and_identity_guards_remain_required(self):
        for key, value in [('GITHUB_ACTIONS', 'false'), ('RUNNER_ENVIRONMENT', 'self-hosted'),
                           ('GITHUB_REPOSITORY', 'other/repo'), ('RAILS_ENV', 'production'),
                           ('GITHUB_SHA', 'short'), ('GIT_DIR', '/unexpected'), ('GIT_WORK_TREE', '/unexpected')]:
            with self.subTest(key=key), self.assertRaises(RuntimeError):
                require_runner({**self.environment, key: value})


if __name__ == '__main__':
    unittest.main()
