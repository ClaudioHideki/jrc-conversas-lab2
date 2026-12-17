"""Credential admission and request scope for a synthetic, manually approved CI pilot."""
import hashlib
import re
from datetime import datetime, timezone
from policy import Denied, require, repository, sha

PUBLIC = "ClaudioHideki/jrc-conversas-lab2"
ENVIRONMENT = "control-desk-private-evidence"
BRANCH = "codex/control-desk-private-evidence-pilot"


def timestamp(value):
    try:
        result = datetime.fromisoformat(value.replace("Z", "+00:00"))
        require(result.tzinfo is not None, "E_TOKEN_RECEIPT")
        return result.timestamp()
    except Denied:
        raise
    except Exception:
        raise Denied("E_TOKEN_RECEIPT") from None


def token_receipt(value, token, expected_repository, expected_id, role, now):
    require(isinstance(value, dict) and value.get("issuer") == "github_app_installation", "E_TOKEN_RECEIPT")
    require(isinstance(token, str) and token.startswith("ghs_"), "E_TOKEN_TYPE")
    require(value.get("token_sha256") == hashlib.sha256(token.encode()).hexdigest(), "E_TOKEN_BINDING")
    require(role in {"reader", "writer"}, "E_TOKEN_ROLE")
    require(value.get("repositories") == [{"id": expected_id, "full_name": repository(expected_repository)}],
            "E_TOKEN_SCOPE")
    permissions = value.get("permissions")
    required = {"contents": "read" if role == "reader" else "write"}
    require(isinstance(permissions, dict) and all(permissions.get(k) == v for k, v in required.items()),
            "E_TOKEN_SCOPE")
    require(set(permissions) <= {"contents", "metadata"} and permissions.get("metadata", "read") == "read",
            "E_TOKEN_SCOPE")
    issued, expires = timestamp(value["issued_at"]), timestamp(value["expires_at"])
    require(0 < expires - issued <= 3600 and issued <= now + 60, "E_TOKEN_LIFETIME")
    require(1200 <= expires - now <= 3660, "E_TOKEN_LIFETIME")
    # GitHub's issuance response must be reviewed outside this runner. These checks
    # bind that attestation to the supplied token; read-only API calls cannot prove
    # the absence of every extra GitHub permission.
    return {"repository_id": expected_id, "permissions": dict(permissions),
            "issued_at": value["issued_at"], "expires_at": value["expires_at"], "role": role}


def environment_policy(metadata, branch_policies, expected_reviewer):
    require(metadata.get("name") == ENVIRONMENT and metadata.get("can_admins_bypass") is False,
            "E_ENVIRONMENT")
    require(metadata.get("deployment_branch_policy") ==
            {"protected_branches": False, "custom_branch_policies": True}, "E_ENVIRONMENT")
    rules = metadata.get("protection_rules", [])
    reviews = [row for row in rules if row.get("type") == "required_reviewers"]
    require(len(reviews) == 1 and
            reviews[0].get("reviewers") == [{"type": "User", "reviewer": {"id": expected_reviewer}}],
            "E_ENVIRONMENT")
    require(branch_policies.get("total_count") == 1, "E_ENVIRONMENT")
    rows = branch_policies.get("branch_policies", [])
    require(len(rows) == 1 and rows[0].get("name") == BRANCH and rows[0].get("type") == "branch",
            "E_ENVIRONMENT")


def installation_repositories(value, expected_repository, expected_id):
    require(value.get("total_count") == 1 and len(value.get("repositories", [])) == 1,
            "E_TOKEN_SCOPE")
    row = value["repositories"][0]
    require(row.get("id") == expected_id and row.get("full_name") == expected_repository
            and row.get("private") is True, "E_TOKEN_SCOPE")


class RequestScope:
    def __init__(self, repo, role, prefix=None, base_commit=None):
        self.repo = repository(repo)
        require(self.repo != PUBLIC and role in {"reader", "writer"}, "E_TOKEN_SCOPE")
        self.role = role
        self.prefix = prefix
        self.base_commit = base_commit
        if role == "writer":
            require(isinstance(prefix, str) and re.fullmatch(r"control-desk/[0-9]+/1", prefix) is not None,
                    "E_TOKEN_SCOPE")
            sha(base_commit)

    def check(self, method, path, payload):
        root = "repos/" + self.repo
        require(method in {"GET", "POST"}, "E_HTTP_SCOPE")
        if method == "GET":
            require(payload is None, "E_HTTP_SCOPE")
            if path == root:
                return
            relative = path.removeprefix(root + "/")
            require(relative != path and re.fullmatch(r"git/(?:commits|trees|blobs)/[0-9a-f]{40}", relative)
                    is not None, "E_HTTP_SCOPE")
            return
        require(self.role == "writer" and isinstance(payload, dict), "E_HTTP_SCOPE")
        allowed = {root + "/git/" + suffix for suffix in ["blobs", "trees", "commits", "refs"]}
        require(path in allowed, "E_HTTP_SCOPE")
        if path.endswith("/refs"):
            require(payload == {"ref": "refs/heads/codex/hosted-evidence-" + self.prefix.replace("/", "-"),
                                "sha": sha(payload.get("sha"))}, "E_HTTP_SCOPE")
        elif path.endswith("/commits"):
            require(payload.get("parents") == [self.base_commit]
                    and payload.get("message") == "Preserve isolated validation evidence", "E_HTTP_SCOPE")
            sha(payload.get("tree"))
        elif path.endswith("/trees"):
            sha(payload.get("base_tree"))
            require(isinstance(payload.get("tree"), list) and 0 < len(payload["tree"]) <= 400,
                    "E_HTTP_SCOPE")
            names = []
            for row in payload["tree"]:
                require(row.get("path", "").startswith(self.prefix + "/") and ".." not in row["path"]
                        and row.get("mode") == "100644" and row.get("type") == "blob", "E_HTTP_SCOPE")
                sha(row.get("sha"))
                names.append(row["path"])
            require(len(names) == len(set(names)), "E_HTTP_SCOPE")


def normalized_review(metadata):
    # The API supplies extra public user metadata. Preserve only the reviewer id
    # needed by the policy; do not compare against an artificially shortened row.
    result = dict(metadata)
    rules = []
    for source in metadata.get("protection_rules", []):
        row = dict(source)
        if row.get("type") == "required_reviewers":
            row["reviewers"] = [{"type": item.get("type"),
                                 "reviewer": {"id": item.get("reviewer", {}).get("id")}}
                                for item in row.get("reviewers", [])]
        rules.append(row)
    result["protection_rules"] = rules
    return result
