"""Lightweight provenance regressions. No Rails, browser, network or generated fixture tree."""
from copy import deepcopy
from pathlib import Path
import unittest

from jrc_call_center_traceability import build, merge_requirement, read_json, FOLDER, OUTPUT


class TraceabilityTest(unittest.TestCase):
    def setUp(self):
        self.requirement = {
            "id": "D1-P0001-C01", "expected": "Preserve the original requirement.",
            "sources": [{"document": "doc1", "paragraph": 1, "clause": 1}],
            "status": "implementado", "figures": [1],
            "code_reference_ids": [0], "test_reference_ids": [0],
        }
        self.figure = {
            "figure": 1, "code": [{"path": "app/original.rb"}],
            "tests_native_related": [{"path": "spec/original_spec.rb"}],
        }

    def test_complement_keeps_both_literal_sources_without_replacing_the_base(self):
        complement = deepcopy(self.requirement)
        complement["sources"] = [{"document": "doc2", "paragraph": 2, "clause": 1}]
        result = merge_requirement([
            ("figure-01.json", self.requirement, self.figure),
            ("figure-02.json", complement, self.figure),
        ])
        self.assertEqual([row["document"] for row in result["sources"]], ["doc1", "doc2"])
        self.assertEqual(len(result["source_assessments"]), 2)
        self.assertEqual(result["related_code_paths"], ["app/original.rb"])

    def test_conflicting_acceptance_is_preserved_and_never_promoted(self):
        pending = deepcopy(self.requirement)
        pending["status"] = "pendente"
        result = merge_requirement([
            ("figure-01.json", self.requirement, self.figure),
            ("figure-02.json", pending, self.figure),
        ])
        self.assertEqual(result["status"], "pendente")
        self.assertTrue(result["status_conflict_requires_literal_review"])

    def test_different_literal_text_cannot_be_silently_deduplicated(self):
        changed = deepcopy(self.requirement)
        changed["expected"] = "An unrelated newer requirement."
        with self.assertRaises(AssertionError):
            merge_requirement([
                ("figure-01.json", self.requirement, self.figure),
                ("figure-02.json", changed, self.figure),
            ])

    def test_unknown_status_or_broken_code_reference_fails_closed(self):
        for field, value in [("status", "approved_by_test_count"), ("code_reference_ids", [42])]:
            changed = deepcopy(self.requirement)
            changed[field] = value
            with self.assertRaises(AssertionError):
                merge_requirement([("figure-01.json", changed, self.figure)])

    def test_partial_scope_review_keeps_its_origin_without_granting_acceptance(self):
        self.requirement["status"] = "parcial"
        self.requirement["current_scope_review_20261209"] = {"whole_requirement_accepted": False}
        result = merge_requirement([("figure-01.json", self.requirement, self.figure)])
        self.assertEqual(result["status"], "parcial")
        self.assertEqual(result["source_assessments"][0]["scope_review_field"], "current_scope_review_20261209")
        self.assertEqual(result["literal_acceptance_review_refs"], [])

    def test_current_implementation_is_not_promoted_to_literal_acceptance(self):
        self.requirement["status"] = "implementado_sem_aceite"
        self.requirement["current_functional_review_20261209"] = {
            "implementation_present": True, "literal_requirement_accepted": False,
            "code_paths": ["app/current.rb"], "targeted_test_paths": ["spec/current_spec.rb"],
        }
        result = merge_requirement([("figure-01.json", self.requirement, self.figure)])
        self.assertEqual(result["status"], "implementado_sem_aceite")
        self.assertIn("app/current.rb", result["related_code_paths"])
        self.assertIn("spec/current_spec.rb", result["related_native_tests"])
        self.assertEqual(len(result["functional_review_refs_not_acceptance"]), 1)
        self.assertEqual(result["literal_acceptance_review_refs"], [])
        self.requirement["current_functional_review_20261209"]["literal_requirement_accepted"] = True
        with self.assertRaises(AssertionError):
            merge_requirement([("figure-01.json", self.requirement, self.figure)])

    def test_prepared_graph_preserves_clause_status_and_does_not_become_browser_acceptance(self):
        self.requirement["status"] = "pendente"
        self.requirement["native_graph_candidate_20261209"] = {
            "internal_implemented_not_yet_accepted": True, "status_not_promoted": True,
        }
        result = merge_requirement([("figure-20.json", self.requirement, self.figure)])
        self.assertEqual(result["status"], "pendente")
        self.assertEqual(len(result["candidate_implementation_refs_not_acceptance"]), 1)
        self.assertEqual(result["literal_acceptance_review_refs"], [])

    def test_prepared_source_metadata_does_not_approve_the_literal_requirement(self):
        self.requirement["status"] = "pendente"
        self.requirement["native_provenance_candidate_20261209"] = {
            "implemented_awaiting_native_acceptance": True, "status_not_changed": True,
        }
        result = merge_requirement([("figure-20.json", self.requirement, self.figure)])
        self.assertEqual(result["status"], "pendente")
        self.assertIn("app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingAnalysis.vue",
                      result["related_code_paths"])
        self.assertEqual(len(result["candidate_implementation_refs_not_acceptance"]), 1)
        self.assertEqual(result["literal_acceptance_review_refs"], [])

    def test_repository_has_one_canonical_554_id_23_figure_matrix(self):
        root = Path(__file__).resolve().parents[1]
        result = build(root)
        self.assertEqual(result, read_json(root / FOLDER / OUTPUT))
        self.assertEqual(len({row["id"] for row in result["requirements"]}), 554)
        self.assertEqual(sum(result["counts"].values()), 554)
        self.assertEqual([row["figure"] for row in result["figures"]], list(range(1, 24)))
        self.assertEqual(result["document_policy"]["complement"], "doc2")
        self.assertFalse(result["whole_project_accepted"])


if __name__ == "__main__":
    unittest.main()
