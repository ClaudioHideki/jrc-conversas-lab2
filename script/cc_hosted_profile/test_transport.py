"""Synthetic private transfer regressions. No files, network, or credentials."""
import base64
import copy
import hashlib
import json
import sys
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

if "profile_transport" in sys.modules:
    transport = sys.modules["profile_transport"]
else:
    import transport

policy = sys.modules.get("policy")
REPO = "synthetic-archive/evidence"
BASE = "a" * 40


class Fake:
    def __init__(self):
        self.metadata = {"private": True, "visibility": "private", "full_name": REPO, "id": 88}
        self.trees = {"b" * 40: []}
        self.commits = {BASE: {"sha": BASE, "tree": {"sha": "b" * 40}}}
        self.blobs = {}
        self.refs = {}
        self.calls = []
        self.corrupt = False
        self._token = "synthetic-reader-token-placeholder"

    def request(self, method, path, payload=None):
        self.calls.append((method, path, copy.deepcopy(payload)))
        prefix = "repos/" + REPO
        if method == "GET":
            if path == prefix:
                return copy.deepcopy(self.metadata)
            for name, collection in [("commits", self.commits), ("trees", self.trees), ("blobs", self.blobs)]:
                start = prefix + "/git/" + name + "/"
                if path.startswith(start):
                    key = path[len(start):]
                    value = copy.deepcopy(collection[key])
                    if name == "trees":
                        return {"sha": key, "truncated": False, "tree": value}
                    if name == "blobs" and self.corrupt:
                        value["content"] = base64.b64encode(b"tampered").decode()
                    return value
            raise AssertionError("Unexpected synthetic GET")
        if path.endswith("/git/blobs"):
            body = base64.b64decode(payload["content"])
            oid = transport.blob_oid(body)
            self.blobs[oid] = {"sha": oid, "size": len(body), "encoding": "base64",
                               "content": payload["content"]}
            return {"sha": oid}
        if path.endswith("/git/trees"):
            require_base = payload["base_tree"]
            assert require_base in self.trees
            root = {}
            for entry in payload["tree"]:
                parts = entry["path"].split("/")
                current = root
                for part in parts[:-1]:
                    current = current.setdefault(part, {})
                current[parts[-1]] = entry
            def save(current):
                rows = []
                for name, node in sorted(current.items()):
                    if "sha" in node:
                        rows.append({**node, "path": name})
                    else:
                        rows.append({"path": name, "type": "tree", "mode": "040000", "sha": save(node)})
                oid = hashlib.sha1(json.dumps(rows, sort_keys=True).encode()).hexdigest()
                self.trees[oid] = rows
                return oid
            return {"sha": save(root)}
        if path.endswith("/git/commits"):
            oid = hashlib.sha1(json.dumps(payload, sort_keys=True).encode()).hexdigest()
            self.commits[oid] = {"sha": oid, "tree": {"sha": payload["tree"]}, "parents": payload["parents"]}
            return {"sha": oid}
        if path.endswith("/git/refs"):
            if payload["ref"] in self.refs:
                raise transport.Denied("E_HTTP")
            self.refs[payload["ref"]] = payload["sha"]
            return {"ref": payload["ref"], "object": {"sha": payload["sha"]}}
        raise AssertionError("Unexpected synthetic request")


def archive(fake=None, files=None):
    fake = fake or Fake()
    result = transport.archive(fake, REPO, 88, BASE, "control-desk/100/1",
                               files or {"rspec.json": b'{"synthetic":true}'},
                               {"product_sha": "c" * 40, "profile_sha": "d" * 40})
    return fake, result


class TransferTests(unittest.TestCase):
    def test_git_blob_hash(self):
        self.assertEqual(transport.blob_oid(b"test content\n"), "d670460b4b4aece5915caf5c68d12f560a9fe3e4")

    def test_valid_blob(self):
        data = b"synthetic proof"
        oid = transport.blob_oid(data)
        self.assertEqual(transport.blob_bytes({"sha": oid, "size": len(data), "encoding": "base64",
                         "content": base64.b64encode(data).decode()}, oid), data)

    def test_reject_wrong_blob_hash(self):
        with self.assertRaises(transport.Denied):
            transport.blob_bytes({"sha": "a" * 40, "size": 1, "encoding": "base64", "content": "eA=="}, "a" * 40)

    def test_reject_oversized_blob(self):
        with self.assertRaises(transport.Denied):
            transport.blob_bytes({"sha": "a" * 40, "size": 100, "encoding": "base64", "content": ""}, "a" * 40, 20)

    def test_reject_invalid_base64(self):
        with self.assertRaises(transport.Denied):
            transport.blob_bytes({"sha": "a" * 40, "size": 1, "encoding": "base64", "content": "%"}, "a" * 40)

    def test_private_destination_required(self):
        fake = Fake(); fake.metadata["private"] = False
        with self.assertRaises(transport.Denied):
            archive(fake)
        self.assertFalse(any(method == "POST" for method, _, _ in fake.calls))

    def test_archive_recovers_through_commit_tree(self):
        fake, result = archive()
        self.assertTrue(result["verified"])
        self.assertEqual(len(fake.refs), 1)
        self.assertEqual(result["manifest"]["rspec.json"]["sha256"],
                         hashlib.sha256(b'{"synthetic":true}').hexdigest())
        self.assertTrue(any("/git/trees/" in path for method, path, _ in fake.calls if method == "GET"))

    def test_no_ref_update_or_delete(self):
        fake, _ = archive()
        self.assertTrue(all(method in {"GET", "POST"} for method, _, _ in fake.calls))
        self.assertEqual([BASE], list(fake.commits.values())[-1]["parents"])
        self.assertEqual(len([1 for method, path, _ in fake.calls if method == "POST" and path.endswith("/git/refs")]), 1)

    def test_existing_branch_is_not_overwritten(self):
        fake, _ = archive()
        previous = dict(fake.refs)
        with self.assertRaises(transport.Denied):
            archive(fake)
        self.assertEqual(fake.refs, previous)

    def test_recovery_tamper_fails(self):
        fake = Fake(); fake.corrupt = True
        with self.assertRaises(transport.Denied):
            archive(fake)

    def test_traversal_rejected_before_writes(self):
        fake = Fake()
        with self.assertRaises(transport.Denied):
            archive(fake, {"../outside.json": b"synthetic"})
        self.assertFalse(any(method == "POST" for method, _, _ in fake.calls))

    def test_manifest_name_collision_rejected(self):
        with self.assertRaises(transport.Denied):
            archive(files={"manifest.json": b"synthetic"})

    def test_archive_reserves_space_for_manifest(self):
        with self.assertRaises(transport.Denied):
            archive(files={str(i) + ".json": b"x" for i in range(400)})

    def test_private_key_rejected(self):
        with self.assertRaises(transport.Denied):
            transport.prepare_evidence({"log.txt": b"-----BEGIN PRIVATE KEY-----"}, [])

    def test_known_secret_redacted_before_hash(self):
        result = transport.prepare_evidence({"log.txt": b"synthetic-known-secret"}, ["synthetic-known-secret"])
        self.assertEqual(result["log.txt"], b"[REDACTED]")

    def test_binary_secret_rejected(self):
        with self.assertRaises(transport.Denied):
            transport.prepare_evidence({"screen.png": b"PNG synthetic-known-secret"}, ["synthetic-known-secret"])

    def test_unknown_archive_type_rejected(self):
        with self.assertRaises(transport.Denied):
            transport.prepare_evidence({"database.dump": b"synthetic"}, [])

    def test_common_live_credential_rejected(self):
        with self.assertRaises(transport.Denied):
            transport.prepare_evidence({"log.txt": b"password=synthetic-unredacted"}, [])

    def test_valid_report_accepted(self):
        result = transport.prepare_evidence({"rspec.json": b'{"examples":16,"failures":0}'}, [])
        self.assertEqual(result["rspec.json"], b'{"examples":16,"failures":0}')

    def test_token_repr_is_constant(self):
        self.assertEqual(repr(transport.Client("synthetic-token-placeholder", REPO)), "<PrivateClient>")

    def test_unsupported_http_method_rejected(self):
        with self.assertRaises(transport.Denied):
            transport.Client("synthetic-token-placeholder", REPO).request("PATCH", "repos/" + REPO)

    def test_http_path_escape_rejected(self):
        with self.assertRaises(transport.Denied):
            transport.Client("synthetic-token-placeholder", REPO).request("GET", "repos/" + REPO + "?outside=true")


class ArtifactTests(unittest.TestCase):
    def fixture(self):
        body = b"synthetic artifact bytes"
        proof = {"repository": REPO, "artifact_id": 12, "run_id": 34,
                 "infrastructure_sha": "a" * 40, "bytes": len(body),
                 "sha256": hashlib.sha256(body).hexdigest()}
        metadata = {"id": 12, "expired": False, "workflow_run": {"id": 34, "head_sha": "a" * 40},
                    "size_in_bytes": len(body), "digest": "sha256:" + proof["sha256"]}
        fake = Fake()
        fake.request = lambda *args: metadata
        return fake, proof, metadata, body

    def test_mismatched_artifact_identity_rejected(self):
        fake, proof, metadata, _ = self.fixture(); metadata["workflow_run"]["id"] = 99
        with self.assertRaises(transport.Denied):
            transport.recover_artifact(fake, proof)

    def test_expired_artifact_rejected(self):
        fake, proof, metadata, _ = self.fixture(); metadata["expired"] = True
        with self.assertRaises(transport.Denied):
            transport.recover_artifact(fake, proof)

    def test_artifact_redirect_does_not_receive_authorization(self):
        fake, proof, metadata, body = self.fixture()
        location = "https://synthetic.blob.core.windows.net/fixture?synthetic=true"
        class Opener:
            def open(self, request, timeout):
                self.request = request
                raise HTTPError(request.full_url, 302, "redirect", {"Location": location}, None)
        class Response:
            url = location
            def read(self, size): return body
            def __enter__(self): return self
            def __exit__(self, *args): return False
        opener = Opener()
        with patch.object(transport.urllib.request, "build_opener", return_value=opener), patch.object(
                transport.urllib.request, "urlopen", return_value=Response()) as second:
            result, _ = transport.recover_artifact(fake, proof)
        self.assertEqual(result, body)
        self.assertEqual(second.call_args.args, (location,))
        self.assertEqual(second.call_args.kwargs, {"timeout": 60})
        self.assertTrue(opener.request.has_header("Authorization"))

    def test_untrusted_redirect_denied_without_second_request(self):
        fake, proof, _, _ = self.fixture()
        class Opener:
            def open(self, request, timeout):
                raise HTTPError(request.full_url, 302, "redirect", {"Location": "https://untrusted.invalid/data"}, None)
        with patch.object(transport.urllib.request, "build_opener", return_value=Opener()), patch.object(
                transport.urllib.request, "urlopen") as second:
            with self.assertRaises(transport.Denied):
                transport.recover_artifact(fake, proof)
            second.assert_not_called()


if __name__ == "__main__":
    unittest.main()
