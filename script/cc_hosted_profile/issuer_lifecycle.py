"""Outside-runner GitHub App token lifecycle. No private key storage or public output."""
import hashlib
import json
import os
import re
import urllib.error
import urllib.request
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime

class IssuerBlocked(Exception):
    pass

def require(value, code):
    if not value:
        raise IssuerBlocked(code)

def external_only(environment):
    require(environment.get("GITHUB_ACTIONS") != "true"
            and not environment.get("ACTIONS_RUNTIME_TOKEN")
            and not environment.get("RUNNER_ENVIRONMENT"), "E_EXTERNAL_ISSUER_REQUIRED")

def exact_permissions(value, role):
    expected = "read" if role == "reader" else "write"
    require(isinstance(value, dict) and value.get("contents") == expected
            and set(value) <= {"contents", "metadata"}
            and value.get("metadata", "read") == "read", "E_ISSUER_SCOPE")

def instant(value):
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
        require(parsed.tzinfo is not None, "E_ISSUER_EXPIRY")
        return parsed.timestamp()
    except IssuerBlocked:
        raise
    except Exception:
        raise IssuerBlocked("E_ISSUER_EXPIRY") from None

def token_response(response, request, issued_at):
    token = response.get("token")
    require(isinstance(token, str) and token.startswith("ghs_"), "E_ISSUER_TOKEN")
    exact_permissions(response.get("permissions"), request["role"])
    repositories = response.get("repositories", [])
    require(len(repositories) == 1 and repositories[0].get("id") == request["repository_id"]
            and repositories[0].get("full_name") == request["repository"]
            and repositories[0].get("private") is True, "E_ISSUER_SCOPE")
    require(0 < instant(response["expires_at"]) - instant(issued_at) <= 3600, "E_ISSUER_EXPIRY")
    return {"issuer": "github_app_installation", "repositories": [
                {"id": request["repository_id"], "full_name": request["repository"]}],
            "permissions": dict(response["permissions"]), "issued_at": issued_at,
            "expires_at": response["expires_at"],
            "token_sha256": hashlib.sha256(token.encode()).hexdigest()}

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None

class IssuerHTTP:
    """Only the App/installation endpoints needed for issuance and invalidation."""
    def call(self, method, path, token, payload=None):
        allowed = (
            method == "GET" and path in {"app", "installation/repositories?per_page=100"}
            or method == "GET" and re.fullmatch(r"app/installations/[0-9]+", path) is not None
            or method == "POST" and re.fullmatch(r"app/installations/[0-9]+/access_tokens", path) is not None
            or method == "DELETE" and path == "installation/token"
        )
        require(allowed, "E_ISSUER_ENDPOINT")
        external_only(os.environ)
        body = None if payload is None else json.dumps(payload).encode()
        request = urllib.request.Request("https://api.github.com/" + path, data=body, method=method,
                  headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                           "Content-Type": "application/json"})
        try:
            with urllib.request.build_opener(NoRedirect).open(request, timeout=30) as response:
                raw = response.read(1024 ** 2 + 1)
                require(len(raw) <= 1024 ** 2, "E_ISSUER_RESPONSE")
                return {"status": response.status, "body": json.loads(raw) if raw else {},
                        "date": response.headers.get("Date")}
        except urllib.error.HTTPError as error:
            # Never preserve error bodies, Authorization, signed URLs or tokens.
            return {"status": error.code, "body": {}}
        except IssuerBlocked:
            raise
        except Exception:
            raise IssuerBlocked("E_ISSUER_HTTP_UNKNOWN_NO_RETRY") from None

class IssuerSession:
    def __init__(self, api=None, environment=None):
        external_only(os.environ if environment is None else environment)
        self._api = api or IssuerHTTP()
        self._attempted = set()
        self._tokens = {}
        self._receipts = {}
        self._identities = {}

    def __repr__(self):
        return "<IssuerSession redacted>"

    def __getstate__(self):
        raise IssuerBlocked("E_ISSUER_SERIALIZATION")

    def issue(self, request, app_jwt):
        role = request["role"]
        require(role in {"reader", "writer"} and role not in self._attempted, "E_ISSUER_ONE_ATTEMPT")
        self._attempted.add(role)  # Includes ambiguous network results; never retry.
        for key in ["app_id", "installation_id", "repository_id", "owner_id"]:
            require(type(request[key]) is int and request[key] > 0, "E_ISSUER_IDENTITY")
        require(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", request["repository"]) is not None,
                "E_ISSUER_IDENTITY")
        require(all(request["app_id"] != value["app_id"] and request["installation_id"] != value["installation_id"]
                    and request["repository_id"] != value["repository_id"] for value in self._identities.values()),
                "E_ISSUER_SEPARATE_APPS_REQUIRED")
        require(request.get("registration_selected_repository_reviewed") is True,
                "E_APP_REGISTRATION_REVIEW_REQUIRED")
        app = self._api.call("GET", "app", app_jwt)
        require(app["status"] == 200 and app["body"]["id"] == request["app_id"]
                and app["body"]["owner"]["id"] == request["owner_id"], "E_ISSUER_IDENTITY")
        exact_permissions(app["body"]["permissions"], role)
        installation = self._api.call("GET", "app/installations/" + str(request["installation_id"]), app_jwt)
        require(installation["status"] == 200 and installation["body"]["id"] == request["installation_id"]
                and installation["body"]["app_id"] == request["app_id"]
                and installation["body"]["repository_selection"] == "selected"
                and installation["body"]["account"]["id"] == request["owner_id"], "E_ISSUER_IDENTITY")
        exact_permissions(installation["body"]["permissions"], role)
        result = self._api.call("POST", "app/installations/" + str(request["installation_id"]) + "/access_tokens",
                                app_jwt, {"repository_ids": [request["repository_id"]],
                                          "permissions": {"contents": "read" if role == "reader" else "write"}})
        require(result["status"] == 201, "E_ISSUER_ISSUANCE_UNKNOWN_NO_RETRY")
        # Capture the returned token for cleanup before validating every receipt field.
        token = result["body"].get("token")
        if isinstance(token, str) and token.startswith("ghs_"):
            self._tokens[role] = token
        try:
            issued_at = parsedate_to_datetime(result["date"]).astimezone(timezone.utc).isoformat()
        except Exception:
            raise IssuerBlocked("E_ISSUER_SERVER_DATE") from None
        receipt = token_response(result["body"], request, issued_at)
        visible = self._api.call("GET", "installation/repositories?per_page=100", token)
        require(visible["status"] == 200 and visible["body"]["total_count"] == 1,
                "E_ISSUER_SCOPE")
        repositories = visible["body"]["repositories"]
        require(len(repositories) == 1 and repositories[0]["id"] == request["repository_id"]
                and repositories[0]["full_name"] == request["repository"]
                and repositories[0]["private"] is True, "E_ISSUER_SCOPE")
        self._identities[role] = {key: request[key] for key in ["app_id", "installation_id", "repository_id"]}
        self._receipts[role] = receipt
        return dict(receipt)  # Never the token or App JWT.

    def revoke_all(self):
        results = {}
        for role, token in list(self._tokens.items()):
            try:
                revoked = self._api.call("DELETE", "installation/token", token)
                probe = self._api.call("GET", "installation/repositories?per_page=100", token)
                results[role] = {"revoke_http": revoked["status"], "probe_http": probe["status"],
                                 "issuer_revoked": revoked["status"] == 204 and probe["status"] == 401,
                                 "token_sha256": hashlib.sha256(token.encode()).hexdigest()}
            except Exception:
                results[role] = {"issuer_revoked": False, "reason": "E_ISSUER_REVOCATION_UNKNOWN"}
        return {"owner": "external_issuer", "tokens": results,
                "all_issuer_revoked": len(results) == 2 and set(results) == {"reader", "writer"}
                                     and all(row["issuer_revoked"] for row in results.values())}

    def receipts(self):
        return {role: dict(value) for role, value in self._receipts.items()}

if __name__ == "__main__":
    # No implicit issuance, secret installation or network operation.
    print("EXTERNAL_ISSUER_LIBRARY_ONLY_NO_CREDENTIALS_CREATED")
