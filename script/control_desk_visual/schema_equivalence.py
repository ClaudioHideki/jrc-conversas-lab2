"""Recognize only the reviewed PostgreSQL text-enum casts; preserve every other difference."""
import copy

ENUMS = {
    ("jrc_culture_assets", "culture_asset_kind"): ("kind", ["pdf", "pptx", "docx", "xlsx", "mp4"]),
    ("jrc_culture_grants", "culture_grant_role"): ("role", ["employee", "administrator"]),
    ("jrc_culture_versions", "culture_version_state"): ("state", ["draft", "published", "inactive", "withdrawn"]),
    ("jrc_service_desk_reply_identities", "sd_reply_identity_channel"): ("channel", ["whatsapp", "email"]),
}

def forms(field, values):
    whole = ", ".join("'" + value + "'::character varying" for value in values)
    each = ", ".join("'" + value + "'::character varying::text" for value in values)
    return (f"CHECK ({field}::text = ANY (ARRAY[{whole}]::text[]))",
            f"CHECK ({field}::text = ANY (ARRAY[{each}]))")

def canonical(report):
    result = copy.deepcopy(report)
    seen = set()
    for row in result["constraints"]:
        key = (row["table_name"], row["name"])
        if key not in ENUMS:
            continue
        field, values = ENUMS[key]
        assert row["kind"] == "c" and row["validated"] is True, "Enum check is not validated"
        alternatives = forms(field, values)
        assert row["definition"] in alternatives, "Unreviewed enum expression"
        row["definition"] = alternatives[0]
        seen.add(key)
    assert seen == set(ENUMS), "Reviewed constraints must not be missing"
    if "indexes" in result:
        seen_index = False
        for row in result["indexes"]:
            if (row["table_name"], row["name"]) != ("sip_credentials", "index_active_call_history_extension"):
                continue
            assert row["is_unique"] is row["is_valid"] is row["is_ready"] is True
            alternatives = ("NULLIF((call_history_extension)::text, ''::text)",
                            "NULLIF((call_history_extension)::text, (''::character varying)::text)")
            assert any(part in row["definition"] for part in alternatives), "Unreviewed native extension index"
            row["definition"] = row["definition"].replace(alternatives[1], alternatives[0])
            seen_index = True
        assert seen_index, "Native personal history uniqueness index missing"
    return result
