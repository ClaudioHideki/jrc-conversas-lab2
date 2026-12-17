"""Private transfer for an immutable hosted profile. Never emit HTTP bodies or URLs."""
import base64
import hashlib
import json
import re
import urllib.error
import urllib.parse
import urllib.request
from policy import Denied, sanitize, evidence_manifest, relative_path, repository, require, sha, unique_json, validate_private_destination, verify_recovery

from access_review import RequestScope, installation_repositories

API = "https://api.github.com/"
MAX_REPLY = 30 * 1024 ** 2


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class Client:
    def __init__(self, token, repo, role="reader", prefix=None, base_commit=None):
        require(isinstance(token, str) and len(token) >= 20, "E_CREDENTIAL")
        self._token = token
        self.scope = RequestScope(repo, role, prefix, base_commit)

    def __repr__(self):
        return "<PrivateClient>"

    def request(self, method, path, payload=None):
        self.scope.check(method, path, payload)
        require(method in {"GET", "POST"}, "E_HTTP")
        require(isinstance(path, str) and path.startswith("repos/") and ".." not in path
                and not any(x in path for x in ("?", "#", "\\", "\x00")), "E_HTTP")
        body = None if payload is None else json.dumps(payload, separators=(",", ":")).encode()
        require(body is None or len(body) <= MAX_REPLY, "E_HTTP")
        request = urllib.request.Request(
            API + path, data=body, method=method,
            headers={"Authorization": "Bearer " + self._token, "Accept": "application/vnd.github+json",
                     "X-GitHub-Api-Version": "2022-11-28", "Content-Type": "application/json"},
        )
        try:
            with urllib.request.build_opener(NoRedirect).open(request, timeout=45) as response:
                raw = response.read(MAX_REPLY + 1)
                require(len(raw) <= MAX_REPLY, "E_HTTP_SIZE")
                return unique_json(raw)
        except Denied:
            raise
        except Exception:
            raise Denied("E_HTTP") from None


    def verify_repository(self, repo, expected_id):
        # This endpoint reports token-visible repositories, without requiring
        # administrative access or creating any object.
        request = urllib.request.Request(
            API + "installation/repositories?per_page=100",
            headers={"Authorization": "Bearer " + self._token, "Accept": "application/vnd.github+json"},
        )
        try:
            with urllib.request.build_opener(NoRedirect).open(request, timeout=30) as response:
                raw = response.read(1024 ** 2 + 1)
            require(len(raw) <= 1024 ** 2, "E_TOKEN_SCOPE")
            installation_repositories(unique_json(raw), repo, expected_id)
        except Denied:
            raise
        except Exception:
            raise Denied("E_TOKEN_SCOPE") from None


class PublicReadOnly:
    def request(self, method, path, payload=None):
        root = "repos/ClaudioHideki/jrc-conversas-lab2/"
        require(method == "GET" and payload is None and path.startswith(root), "E_PUBLIC_HTTP")
        relative = path[len(root):]
        require(re.fullmatch(r"git/ref/heads/(?:main|codex/[A-Za-z0-9_./-]+)", relative) is not None
                or relative in {"environments/control-desk-private-evidence",
                                "environments/control-desk-private-evidence/deployment-branch-policies"},
                "E_PUBLIC_HTTP")
        require(".." not in relative, "E_PUBLIC_HTTP")
        request = urllib.request.Request(API + path, headers={"Accept": "application/vnd.github+json"})
        try:
            with urllib.request.build_opener(NoRedirect).open(request, timeout=30) as response:
                raw = response.read(1024 ** 2 + 1)
            require(len(raw) <= 1024 ** 2, "E_PUBLIC_HTTP")
            return unique_json(raw)
        except Denied:
            raise
        except Exception:
            raise Denied("E_PUBLIC_HTTP") from None


def revoke_installation_token(token):
    # Dedicated endpoint only. No generic DELETE capability is added.
    if not isinstance(token, str) or not token.startswith("ghs_"):
        return False
    headers = {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json"}
    opener = urllib.request.build_opener(NoRedirect)
    try:
        request = urllib.request.Request(API + "installation/token", method="DELETE", headers=headers)
        with opener.open(request, timeout=30) as response:
            if response.status != 204:
                return False
        probe = urllib.request.Request(API + "installation/repositories?per_page=1", headers=headers)
        try:
            opener.open(probe, timeout=30)
            return False
        except urllib.error.HTTPError as error:
            return error.code == 401
    except Exception:
        return False


def blob_oid(body):
    return hashlib.sha1(b"blob " + str(len(body)).encode() + b"\0" + body).hexdigest()


def blob_bytes(response, expected_oid, maximum=1024 ** 2):
    try:
        require(response.get("encoding") == "base64", "E_SOURCE")
        size = response["size"]
        require(type(size) is int and 0 < size <= maximum, "E_SOURCE")
        require(isinstance(response["content"], str), "E_SOURCE")
        body = base64.b64decode("".join(response["content"].split()), validate=True)
        require(len(body) == size and response["sha"] == expected_oid
                and blob_oid(body) == expected_oid, "E_SOURCE")
        return body
    except Denied:
        raise
    except Exception:
        raise Denied("E_SOURCE") from None


def private_tree(client, repo, expected_id, commit):
    repository(repo); sha(commit)
    validate_private_destination(client.request("GET", "repos/" + repo), repo, expected_id)
    current = client.request("GET", "repos/" + repo + "/git/commits/" + commit)
    require(current["sha"] == commit, "E_SOURCE")
    tree = sha(current["tree"]["sha"])
    return tree


def read_path(client, repo, tree, path, maximum=1024 ** 2):
    relative_path(path)
    parts = path.split("/")
    for index, part in enumerate(parts):
        result = client.request("GET", "repos/" + repo + "/git/trees/" + sha(tree))
        require(result.get("truncated") is False, "E_SOURCE")
        names = [row["path"] for row in result["tree"]]
        require(len(names) == len(set(names)), "E_SOURCE")
        matches = [row for row in result["tree"] if row["path"] == part]
        require(len(matches) == 1, "E_SOURCE")
        row = matches[0]
        if index < len(parts) - 1:
            require(row["type"] == "tree" and row["mode"] == "040000", "E_SOURCE")
            tree = sha(row["sha"])
        else:
            require(row["type"] == "blob" and row["mode"] in {"100644", "100755"}, "E_SOURCE")
            oid = sha(row["sha"])
            return blob_bytes(client.request("GET", "repos/" + repo + "/git/blobs/" + oid), oid, maximum)


def read_worker(client, repo, tree, manifest):
    result = {}
    for row in manifest:
        path = relative_path(row["path"])
        require(path not in result, "E_SOURCE")
        body = read_path(client, repo, tree, path)
        require(len(body) == row["bytes"] and hashlib.sha256(body).hexdigest() == row["sha256"], "E_SOURCE")
        result[path] = body
    return result


def archive(client, repo, repo_id, base_commit, prefix, files, identity):
    """Append only via a NEW branch; never update or delete any existing ref."""
    sha(base_commit); relative_path(prefix)
    require(re.fullmatch(r"control-desk/[0-9]+/[0-9]+", prefix) is not None, "E_EVIDENCE")
    base_tree = private_tree(client, repo, repo_id, base_commit)
    require(len(files) < 400, "E_EVIDENCE")
    manifest = evidence_manifest(files)
    manifest_name = "manifest.json"
    require(manifest_name not in files, "E_EVIDENCE")
    all_files = dict(files)
    all_files[manifest_name] = (json.dumps(
        {"identity": identity, "files": manifest}, sort_keys=True, separators=(",", ":")
    ) + "\n").encode()
    evidence_manifest(all_files)
    entries = []
    object_ids = {}
    for name, body in sorted(all_files.items()):
        require(len(body) <= 20 * 1024 ** 2, "E_EVIDENCE")
        expected = blob_oid(body)
        response = client.request("POST", "repos/" + repo + "/git/blobs",
                                  {"encoding": "base64", "content": base64.b64encode(body).decode()})
        require(response["sha"] == expected, "E_ARCHIVE")
        object_ids[name] = expected
        entries.append({"path": prefix + "/" + name, "mode": "100644", "type": "blob", "sha": expected})
    tree = client.request("POST", "repos/" + repo + "/git/trees", {"base_tree": base_tree, "tree": entries})
    tree_sha = sha(tree["sha"])
    commit = client.request("POST", "repos/" + repo + "/git/commits",
                            {"message": "Preserve isolated validation evidence", "tree": tree_sha,
                             "parents": [base_commit]})
    commit_sha = sha(commit["sha"])
    branch = "codex/hosted-evidence-" + prefix.replace("/", "-")
    created = client.request("POST", "repos/" + repo + "/git/refs",
                              {"ref": "refs/heads/" + branch, "sha": commit_sha})
    require(created["ref"] == "refs/heads/" + branch and created["object"]["sha"] == commit_sha, "E_ARCHIVE")
    # Recover through the COMMIT TREE, not merely the submitted blob ids.
    recovered_tree = private_tree(client, repo, repo_id, commit_sha)
    recovered = {name: read_path(client, repo, recovered_tree, prefix + "/" + name, 20 * 1024 ** 2)
                 for name in all_files}
    verify_recovery(recovered, evidence_manifest(all_files))
    require(unique_json(recovered[manifest_name])["files"] == manifest, "E_RECOVERY")
    return {"verified": True, "commit": commit_sha, "branch": branch, "manifest": manifest}


def prepare_evidence(files, secrets):
    """Sanitize text before hashing; never alter or emit a binary containing a secret."""
    evidence_manifest(files)
    result = {}
    binary = {".png", ".jpg", ".jpeg", ".webp"}
    text = {".json", ".jsonl", ".log", ".txt", ".csv", ".md"}
    for name, body in files.items():
        extension = "." + name.rsplit(".", 1)[-1].lower() if "." in name else ""
        require(extension in binary | text, "E_EVIDENCE")
        if extension in binary:
            require(not any(secret.encode() in body for secret in secrets if isinstance(secret, str) and len(secret) >= 4), "E_SENSITIVE")
            result[name] = body
        else:
            result[name] = sanitize(body, secrets)
            # Private keys and common live credential assignments must fail closed.
            content = result[name].decode("utf-8")
            require("PRIVATE KEY-----" not in content, "E_SENSITIVE")
            require(re.search(r'(?i)(?:api[_-]?key|password|secret|access[_-]?token)\s*[:=]\s*["\\\']?(?!\[REDACTED\])[^\s"\\\',}]{8,}', content) is None, "E_SENSITIVE")
    evidence_manifest(result)
    return result


def recover_artifact(client, proof):
    """Read one authorized ZIP; never forward an API credential to blob storage."""
    repo = repository(proof["repository"])
    artifact_id = proof["artifact_id"]
    require(type(artifact_id) is int and artifact_id > 0, "E_PROOF")
    metadata = client.request("GET", "repos/" + repo + "/actions/artifacts/" + str(artifact_id))
    digest = proof["sha256"]
    size = proof["bytes"]
    require(type(size) is int and 0 < size <= 32 * 1024 ** 2, "E_PROOF")
    require(isinstance(digest, str) and re.fullmatch("[0-9a-f]{64}", digest) is not None, "E_PROOF")
    require(metadata.get("id") == artifact_id and metadata.get("expired") is False
            and metadata["workflow_run"]["id"] == proof["run_id"]
            and metadata["workflow_run"]["head_sha"] == sha(proof["infrastructure_sha"])
            and metadata["size_in_bytes"] == size and metadata["digest"] == "sha256:" + digest, "E_PROOF")
    url = API + "repos/" + repo + "/actions/artifacts/" + str(artifact_id) + "/zip"
    request = urllib.request.Request(url, headers={"Authorization": "Bearer " + client._token,
                                                  "Accept": "application/vnd.github+json"})
    try:
        urllib.request.build_opener(NoRedirect).open(request, timeout=45)
        raise Denied("E_PROOF_REDIRECT")
    except urllib.error.HTTPError as error:
        require(error.code == 302, "E_PROOF_HTTP")
        location = error.headers.get("Location", "")
    except Denied:
        raise
    except Exception:
        raise Denied("E_PROOF_HTTP") from None
    parsed = urllib.parse.urlparse(location)
    require(parsed.scheme == "https" and not parsed.username and not parsed.password
            and parsed.hostname is not None and parsed.hostname.endswith(
                (".blob.core.windows.net", ".githubusercontent.com", ".actions.githubusercontent.com")), "E_PROOF_REDIRECT")
    try:
        # No Request with headers: the API token is deliberately absent here.
        with urllib.request.urlopen(location, timeout=60) as response:
            require(response.url == location, "E_PROOF_REDIRECT")
            body = response.read(size + 1)
    except Denied:
        raise
    except Exception:
        raise Denied("E_PROOF_HTTP") from None
    require(len(body) == size and hashlib.sha256(body).hexdigest() == digest, "E_PROOF")
    return body, metadata
