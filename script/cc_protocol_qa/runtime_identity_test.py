"""Static identity wiring regression before dependencies, Ruby, Rails or build."""
import json
import os
from pathlib import Path
import re
import unittest

def validate_pin(source, expected):
    pins = re.findall(r"""os\.environ\[['"]PRODUCT_SHA['"]\]\s*==\s*['"]([0-9a-f]{40})['"]""", source)
    if any(pin != expected for pin in pins):
        raise ValueError("stale product SHA in runtime helper")
    if "Native cops on exact changed sources" in source:
        guard = "runpy.run_path(str(Path(os.environ['JRC_QA_INFRASTRUCTURE'])/'script/cc_protocol_qa/validate_product.py'))"
        if source.count(guard) != 1 or source.index(guard) > source.index("os.chdir(root)"):
            raise ValueError("complete source identity must precede native lint")
    return True

class RuntimeIdentityRegression(unittest.TestCase):
    def test_rejects_original_stale_runtime_pin(self):
        with self.assertRaisesRegex(ValueError, "stale product SHA"):
            validate_pin("assert os.environ['PRODUCT_SHA']=='4932ac46bc591336e524d7e787bc199239ea19b2'", "f7fb83e063071e62d87486bcab10c293e7e56004")

    def test_accepts_the_exact_fixed_runtime_pin(self):
        self.assertTrue(validate_pin("assert os.environ['PRODUCT_SHA']=='f7fb83e063071e62d87486bcab10c293e7e56004'", "f7fb83e063071e62d87486bcab10c293e7e56004"))

    def test_rejects_missing_reauthorization_of_complete_source(self):
        with self.assertRaisesRegex(ValueError, "complete source identity"):
            validate_pin("Native cops on exact changed sources\nos.chdir(root)", "f7fb83e063071e62d87486bcab10c293e7e56004")

    def test_all_runtime_helpers_use_the_same_immutable_product(self):
        root=Path(os.environ['JRC_QA_INFRASTRUCTURE'])/'script/cc_protocol_qa'
        manifest=json.loads((root/'overlay.json').read_text())
        for name in ['native_lint.py','validate_product.py','actionlint_large_stdin.py','verify_results.py']:
            with self.subTest(helper=name):
                validate_pin((root/name).read_text(), manifest['candidate_product_sha'])

if __name__ == '__main__':
    unittest.main()
