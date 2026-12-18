"""One deterministic index of the existing literal Word requirements; never infer acceptance from counts."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import posixpath
import xml.etree.ElementTree as ET
import zipfile

STATUSES = ["bloqueado", "pendente", "parcial", "implementado_sem_aceite", "implementado"]
FOLDER = Path("docs/jrc_contact_center/word_traceability")
OUTPUT = "consolidated-requirements.json"


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def merge_requirement(rows):
    first = rows[0][1]
    assert all(row["expected"] == first["expected"] for _, row, _ in rows), first["id"]
    sources = {json.dumps(source, sort_keys=True): source for _, row, _ in rows for source in row["sources"]}
    statuses = {row["status"] for _, row, _ in rows}
    assert statuses <= set(STATUSES), first["id"]
    codes, tests, differences = set(), set(), set()
    assessments = []
    figures = set()
    for filename, row, data in rows:
        figures.update(row.get("figures", []))
        if data.get("figure"):
            figures.add(data["figure"])
        for field, table, result in [
            ("code_reference_ids", "code", codes),
            ("test_reference_ids", "tests_native_related", tests),
        ]:
            for index in row.get(field, []):
                entries = data.get(table, [])
                assert type(index) is int and 0 <= index < len(entries), (filename, row["id"], field, index)
                result.add(entries[index]["path"])
        functional = row.get("current_functional_review_20261209")
        if functional:
            assert functional["implementation_present"] is True
            assert functional["literal_requirement_accepted"] is False
            codes.update(functional["code_paths"])
            tests.update(functional["targeted_test_paths"])
        graph = row.get("native_graph_candidate_20261209")
        if graph:
            assert graph["internal_implemented_not_yet_accepted"] is True and graph["status_not_promoted"] is True
            codes.add("app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.vue")
            tests.update([
                "app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingTranscript.spec.js",
                "tests/playwright/tests/e2e/ui/call-center-timed-transcript-native.mjs",
            ])
        remuneration = row.get("native_remuneration_candidate_20261209")
        if remuneration:
            assert remuneration["implementation_present_not_accepted"] is True
            codes.update(remuneration["code_paths"])
            tests.update(remuneration["tests"])
        provenance = row.get("native_provenance_candidate_20261209")
        if provenance:
            assert provenance["implemented_awaiting_native_acceptance"] is True and provenance["status_not_changed"] is True
            codes.add("app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingAnalysis.vue")
            tests.update([
                "app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingAnalysis.spec.js",
                "tests/playwright/tests/e2e/ui/call-center-quality-review-native.mjs",
            ])
        differences.update(row.get("divergences", []))
        assessment = {"file": filename, "status": row["status"], "requirement_id": row["id"]}
        if "current_scope_review_20261209" in row:
            assessment["scope_review_field"] = "current_scope_review_20261209"
        assessments.append(assessment)
    return {
        "id": first["id"], "expected": first["expected"],
        "sources": sorted(sources.values(), key=lambda row: (row["document"], row["paragraph"], row["clause"])),
        "figures": sorted(figures), "status": min(statuses, key=STATUSES.index),
        "status_conflict_requires_literal_review": len(statuses) > 1,
        "source_assessments": assessments,
        "literal_acceptance_review_refs": [
            {"file": filename, "requirement_id": row["id"], "field": "current_literal_review_20261209"}
            for filename, row, _ in rows if "current_literal_review_20261209" in row
        ],
        "functional_review_refs_not_acceptance": [
            {"file": filename, "requirement_id": row["id"], "field": "current_functional_review_20261209"}
            for filename, row, _ in rows if "current_functional_review_20261209" in row
        ],
        "candidate_implementation_refs_not_acceptance": [
            {"file": filename, "requirement_id": row["id"], "field": field}
            for filename, row, _ in rows
            for field in ["native_graph_candidate_20261209", "native_remuneration_candidate_20261209", "native_provenance_candidate_20261209"]
            if field in row
        ],
        "related_code_paths": sorted(codes), "related_native_tests": sorted(tests),
        "reference_granularity": "Related family references, not proof that each literal clause has passed.",
        "historical_divergences_to_reconcile": sorted(differences),
    }


def build(root):
    folder = root / FOLDER
    index = read_json(folder / "index.json")
    names = [f"figure-{number:02}.json" for number in range(1, 24)] + ["global-requirements.json"]
    grouped, figures, source_hashes = {}, [], {}
    for name in names:
        path = folder / name
        source_hashes[name] = hashlib.sha256(path.read_bytes()).hexdigest()
        data = read_json(path)
        ids = [row["id"] for row in data["requirements"]]
        assert len(ids) == len(set(ids)), name
        if data.get("figure"):
            figures.append({
                "figure": data["figure"], "title": data["title"], "source_file": name,
                "image_sha256": data["image"]["sha256"],
                "same_verified_reference_in_both_documents": data["image"]["present_in_both_verified_documents"],
                "requirement_ids": ids, "whole_figure_accepted": False,
            })
        for row in data["requirements"]:
            grouped.setdefault(row["id"], []).append((name, row, data))
    requirements = [merge_requirement(grouped[key]) for key in sorted(grouped)]
    assert len(requirements) == 554
    assert sum(len(rows) for rows in grouped.values()) == 689
    assert [row["figure"] for row in figures] == list(range(1, 24))
    known_docs = {doc["id"] for doc in index["documents"]}
    assert known_docs == {"doc1", "doc2"}
    for requirement in requirements:
        assert requirement["sources"] and all(row["document"] in known_docs for row in requirement["sources"])
    return {
        "format_version": 1,
        "project": "Single integrated JRC Control Desk Part 1",
        "document_policy": {
            "base": "doc1", "complement": "doc2",
            "explicit_update": "An explicit doc2 update prevails only for the identified rule; all other doc1 requirements remain.",
            "ambiguous_conflict": "Record the contradiction; preserve safe behavior until a functional decision.",
            "no_duplicate_modules": True,
            "approved_additional_decisions": "Retained unless they contradict an explicit source requirement.",
        },
        "documents": index["documents"],
        "requirements_unique_count": 554, "source_assessment_count": 689,
        "status_resolution": "Conservative existing literal status; never promote by CI totals or discard a source assessment.",
        "counts": dict(sorted(Counter(row["status"] for row in requirements).items())),
        "status_conflicts_requiring_review": [row["id"] for row in requirements if row["status_conflict_requires_literal_review"]],
        "explicit_caption_updates": index["caption_differences"],
        "source_file_sha256": source_hashes,
        "figures": figures, "requirements": requirements,
        "current_code_review": "Historical gaps and acceptance scopes require reconciliation against current code and observable evidence; this consolidation grants no new acceptance.",
        "whole_project_accepted": False,
    }


def verify_words(matrix, directory):
    documents = {}
    for document in matrix["documents"]:
        path = directory / document["name"]
        assert hashlib.sha256(path.read_bytes()).hexdigest() == document["sha256"], document["name"]
        with zipfile.ZipFile(path) as archive:
            body = ET.fromstring(archive.read("word/document.xml"))
            relations = ET.fromstring(archive.read("word/_rels/document.xml.rels"))
            images = {row.attrib["Id"]: row for row in relations}
            blips = body.findall(".//{http://schemas.openxmlformats.org/drawingml/2006/main}blip")
            assert len(blips) == document["drawings"] == 23
            for figure, blip in zip(matrix["figures"], blips):
                relation = images[blip.attrib["{http://schemas.openxmlformats.org/officeDocument/2006/relationships}embed"]]
                assert relation.attrib.get("TargetMode") != "External"
                target = posixpath.normpath("word/" + relation.attrib["Target"])
                assert target.startswith("word/media/")
                assert hashlib.sha256(archive.read(target)).hexdigest() == figure["image_sha256"], (document["id"], figure["figure"])
        paragraphs = body.findall(".//{http://schemas.openxmlformats.org/wordprocessingml/2006/main}body//{http://schemas.openxmlformats.org/wordprocessingml/2006/main}p")
        documents[document["id"]] = [" ".join("".join(p.itertext()).split()) for p in paragraphs]
        assert len(paragraphs) == document["paragraphs_read"]
    checked = 0
    for requirement in matrix["requirements"]:
        for source in requirement["sources"]:
            text = documents[source["document"]][source["paragraph"]]
            assert " ".join(requirement["expected"].split()) in text, (requirement["id"], source)
            checked += 1
    return checked


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--word-dir", type=Path)
    args = parser.parse_args()
    matrix = build(args.root)
    checked = verify_words(matrix, args.word_dir) if args.word_dir else None
    destination = args.root / FOLDER / OUTPUT
    content = json.dumps(matrix, ensure_ascii=False, indent=2) + "\n"
    if args.write:
        destination.write_text(content, encoding="utf-8", newline="\n")
    else:
        assert destination.read_text(encoding="utf-8") == content, "Regenerate the consolidated matrix after reviewing source changes."
    print(json.dumps({"requirements": 554, "figures": 23, "source_assessments": 689,
                      "literal_word_references_checked": checked, "counts": matrix["counts"],
                      "status_conflicts": len(matrix["status_conflicts_requiring_review"]),
                      "new_acceptance_granted": False}, ensure_ascii=False))


if __name__ == "__main__":
    main()
