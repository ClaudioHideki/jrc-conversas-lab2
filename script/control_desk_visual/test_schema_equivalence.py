import copy, unittest
from schema_equivalence import ENUMS, canonical, forms

def sample(per_element):
    return {"versions": ["1"], "triggers": [{"name": "synthetic-immutable", "enabled": "O"}],
            "functions": [{"name": "synthetic", "definition": "immutable source"}],
            "constraints": [{"table_name": table, "name": name, "kind": "c", "validated": True,
                             "definition": forms(field, values)[int(per_element)]}
                            for (table, name), (field, values) in ENUMS.items()]}

class SchemaEquivalenceTests(unittest.TestCase):
    def test_only_the_two_reviewed_text_cast_forms_are_equivalent(self):
        self.assertEqual(canonical(sample(False)), canonical(sample(True)))

    def test_reports_are_not_modified(self):
        original = sample(True)
        saved = copy.deepcopy(original)
        canonical(original)
        self.assertEqual(original, saved)

    def test_additional_enum_value_is_rejected(self):
        changed = sample(False)
        changed["constraints"][0]["definition"] = changed["constraints"][0]["definition"].replace("'mp4'::", "'extra'::")
        with self.assertRaises(AssertionError):
            canonical(changed)

    def test_unknown_condition_cannot_be_normalized(self):
        changed = sample(False)
        changed["constraints"][0]["definition"] += " OR true"
        with self.assertRaises(AssertionError):
            canonical(changed)

    def test_unvalidated_constraint_is_rejected(self):
        changed = sample(False)
        changed["constraints"][0]["validated"] = False
        with self.assertRaises(AssertionError):
            canonical(changed)

    def test_missing_constraint_is_rejected(self):
        changed = sample(False)
        changed["constraints"].pop()
        with self.assertRaises(AssertionError):
            canonical(changed)

    def test_other_constraint_changes_remain_visible(self):
        left, right = sample(False), sample(True)
        left["constraints"].append({"table_name": "synthetic", "name": "scope", "definition": "account_id IS NOT NULL"})
        right["constraints"].append({"table_name": "synthetic", "name": "scope", "definition": "true"})
        self.assertNotEqual(canonical(left), canonical(right))

    def test_trigger_changes_remain_visible(self):
        left, right = sample(False), sample(True)
        right["triggers"][0]["enabled"] = "D"
        self.assertNotEqual(canonical(left), canonical(right))

    def test_function_changes_remain_visible(self):
        left, right = sample(False), sample(True)
        right["functions"][0]["definition"] = "different source"
        self.assertNotEqual(canonical(left), canonical(right))

    def test_migration_version_changes_remain_visible(self):
        left, right = sample(False), sample(True)
        right["versions"] = ["2"]
        self.assertNotEqual(canonical(left), canonical(right))


    def test_known_empty_text_index_cast_preserves_unique_index(self):
        left, right = sample(False), sample(True)
        row = {"table_name": "sip_credentials", "name": "index_active_call_history_extension",
               "is_unique": True, "is_valid": True, "is_ready": True,
               "definition": "CREATE UNIQUE INDEX i ON sip_credentials (NULLIF((call_history_extension)::text, ''::text)) WHERE history_authorized_at IS NOT NULL"}
        left["indexes"] = [copy.deepcopy(row)]
        row["definition"] = row["definition"].replace("''::text", "(''::character varying)::text")
        right["indexes"] = [row]
        self.assertEqual(canonical(left), canonical(right))

    def test_index_predicate_changes_remain_visible(self):
        left, right = sample(False), sample(True)
        row = {"table_name": "sip_credentials", "name": "index_active_call_history_extension",
               "is_unique": True, "is_valid": True, "is_ready": True,
               "definition": "CREATE UNIQUE INDEX i ON sip_credentials (NULLIF((call_history_extension)::text, ''::text)) WHERE history_authorized_at IS NOT NULL"}
        left["indexes"] = [copy.deepcopy(row)]
        row["definition"] = row["definition"].replace("IS NOT NULL", "IS NULL")
        right["indexes"] = [row]
        self.assertNotEqual(canonical(left), canonical(right))

    def test_uniqueness_cannot_be_removed(self):
        current = sample(False)
        current["indexes"] = [{"table_name": "sip_credentials", "name": "index_active_call_history_extension",
                               "is_unique": False, "is_valid": True, "is_ready": True,
                               "definition": "NULLIF((call_history_extension)::text, ''::text)"}]
        with self.assertRaises(AssertionError):
            canonical(current)

    def test_ivr_scope_is_required(self):
        for original, altered in [("revision > 0", "revision >= 0"), ("btrim(name::text)", "name::text"),
                                  (" AND ", " OR "), ("archived", "published")]:
            for variant in [True, False]:
                current = sample(variant)
                row = next(r for r in current["constraints"] if r["name"] == "cc_ivr_version_state")
                row["definition"] = row["definition"].replace(original, altered)
                with self.assertRaises(AssertionError):
                    canonical(current)

    def test_whatsapp_states_are_exact(self):
        current = sample(True)
        row = next(r for r in current["constraints"] if r["name"] == "whatsapp_retry_state")
        row["definition"] = row["definition"].replace("'cancelled'", "'retry'")
        with self.assertRaises(AssertionError):
            canonical(current)

if __name__ == "__main__":
    unittest.main()
