"""Synthetic access review; no actual credentials, processes, files, or network."""
import copy
import hashlib
import unittest
from datetime import datetime, timezone
from access_review import Denied, RequestScope, environment_policy, installation_repositories, normalized_review, token_receipt

REPO = "synthetic-owner/qa"
VAULT = "synthetic-owner/evidence"
TOKEN = "ghs_" + "SYNTHETIC_REVIEW_ONLY"
NOW = 1800000000
def iso(value):
    return datetime.fromtimestamp(value, timezone.utc).isoformat()
def receipt(role="reader"):
    return {"issuer": "github_app_installation", "token_sha256": hashlib.sha256(TOKEN.encode()).hexdigest(),
            "repositories": [{"id": 10, "full_name": REPO}],
            "permissions": {"contents": "read" if role == "reader" else "write", "metadata": "read"},
            "issued_at": iso(NOW - 10), "expires_at": iso(NOW + 3590)}
def check(value, role="reader", token=TOKEN):
    return token_receipt(value, token, REPO, 10, role, NOW)
def environment():
    return {"name": "control-desk-private-evidence", "can_admins_bypass": False,
            "deployment_branch_policy": {"protected_branches": False, "custom_branch_policies": True},
            "protection_rules": [{"type": "required_reviewers", "reviewers": [
                {"type": "User", "reviewer": {"id": 12}}]}]}
def branches():
    return {"total_count": 1, "branch_policies": [
        {"name": "codex/control-desk-private-evidence-pilot", "type": "branch"}]}

class CredentialTests(unittest.TestCase):
    def test_minimum_read_scope(self): self.assertEqual(check(receipt())["role"], "reader")
    def test_minimum_write_scope(self): self.assertEqual(check(receipt("writer"), "writer")["role"], "writer")
    def test_wrong_token_fingerprint(self):
        value=receipt(); value["token_sha256"]="0"*64
        with self.assertRaises(Denied): check(value)
    def test_classic_PAT_rejected(self):
        with self.assertRaises(Denied): check(receipt(),token="ghp_"+"SYNTHETIC")
    def test_fine_grained_PAT_not_accepted_as_installation(self):
        with self.assertRaises(Denied): check(receipt(),token="github_pat_"+"SYNTHETIC")
    def test_wrong_issuer(self):
        value=receipt(); value["issuer"]="user_pat"
        with self.assertRaises(Denied): check(value)
    def test_extra_actions_scope_not_needed_by_pilot(self):
        value=receipt(); value["permissions"]["actions"]="read"
        with self.assertRaises(Denied): check(value)
    def test_administrative_scope_rejected(self):
        value=receipt(); value["permissions"]["administration"]="read"
        with self.assertRaises(Denied): check(value)
    def test_packages_scope_rejected(self):
        value=receipt(); value["permissions"]["packages"]="write"
        with self.assertRaises(Denied): check(value)
    def test_workflows_scope_rejected(self):
        value=receipt(); value["permissions"]["workflows"]="write"
        with self.assertRaises(Denied): check(value)
    def test_reader_cannot_have_contents_write(self):
        with self.assertRaises(Denied): check(receipt("writer"))
    def test_writer_requires_contents_write(self):
        with self.assertRaises(Denied): check(receipt(),"writer")
    def test_second_repository_rejected(self):
        value=receipt(); value["repositories"].append({"id":11,"full_name":VAULT})
        with self.assertRaises(Denied): check(value)
    def test_wrong_repository_id(self):
        value=receipt(); value["repositories"][0]["id"]=11
        with self.assertRaises(Denied): check(value)
    def test_wrong_repository_name(self):
        value=receipt(); value["repositories"][0]["full_name"]=VAULT
        with self.assertRaises(Denied): check(value)
    def test_expired_token_rejected(self):
        value=receipt(); value["issued_at"]=iso(NOW-3601); value["expires_at"]=iso(NOW-1)
        with self.assertRaises(Denied): check(value)
    def test_more_than_one_hour_rejected(self):
        value=receipt(); value["expires_at"]=iso(NOW+3591)
        with self.assertRaises(Denied): check(value)
    def test_insufficient_remaining_time_rejected(self):
        value=receipt(); value["expires_at"]=iso(NOW+1199)
        with self.assertRaises(Denied): check(value)
    def test_future_issuance_rejected(self):
        value=receipt(); value["issued_at"]=iso(NOW+61); value["expires_at"]=iso(NOW+3600)
        with self.assertRaises(Denied): check(value)
    def test_timezone_required(self):
        value=receipt(); value["expires_at"]="2026-12-17T12:00:00"
        with self.assertRaises(Denied): check(value)
    def test_exactly_one_visible_private_repository(self):
        installation_repositories({"total_count":1,"repositories":[{"id":10,"full_name":REPO,"private":True}]},REPO,10)
    def test_live_repository_list_cannot_include_another_repo(self):
        with self.assertRaises(Denied):
            installation_repositories({"total_count":2,"repositories":[{"id":10,"full_name":REPO,"private":True}]},REPO,10)
    def test_public_destination_rejected(self):
        with self.assertRaises(Denied):
            installation_repositories({"total_count":1,"repositories":[{"id":10,"full_name":REPO,"private":False}]},REPO,10)

class EnvironmentTests(unittest.TestCase):
    def test_manual_review_with_exact_branch(self): environment_policy(environment(),branches(),12)
    def test_administrator_bypass_denied(self):
        value=environment(); value["can_admins_bypass"]=True
        with self.assertRaises(Denied): environment_policy(value,branches(),12)
    def test_missing_reviewer_denied(self):
        value=environment(); value["protection_rules"]=[]
        with self.assertRaises(Denied): environment_policy(value,branches(),12)
    def test_unapproved_reviewer_denied(self):
        with self.assertRaises(Denied): environment_policy(environment(),branches(),99)
    def test_extra_reviewer_denied(self):
        value=environment(); value["protection_rules"][0]["reviewers"].append({"type":"User","reviewer":{"id":99}})
        with self.assertRaises(Denied): environment_policy(value,branches(),12)
    def test_wildcard_branch_denied(self):
        value=branches(); value["branch_policies"][0]["name"]="codex/*"
        with self.assertRaises(Denied): environment_policy(environment(),value,12)
    def test_same_named_tag_denied(self):
        value=branches(); value["branch_policies"][0]["type"]="tag"
        with self.assertRaises(Denied): environment_policy(environment(),value,12)
    def test_second_branch_denied(self):
        value=branches(); value["total_count"]=2; value["branch_policies"].append({"name":"main","type":"branch"})
        with self.assertRaises(Denied): environment_policy(environment(),value,12)
    def test_allow_all_branches_denied(self):
        value=environment(); value["deployment_branch_policy"]=None
        with self.assertRaises(Denied): environment_policy(value,branches(),12)
    def test_full_api_metadata_preserves_reviewer_check(self):
        value=environment(); value["protection_rules"][0]["reviewers"][0]["reviewer"]["login"]="synthetic"
        environment_policy(normalized_review(value),branches(),12)

class ScopeTests(unittest.TestCase):
    def reader(self): return RequestScope(REPO,"reader")
    def writer(self): return RequestScope(VAULT,"writer","control-desk/100/1","a"*40)
    def test_reader_metadata(self): self.reader().check("GET","repos/"+REPO,None)
    def test_reader_git_blob(self): self.reader().check("GET","repos/"+REPO+"/git/blobs/"+"a"*40,None)
    def test_reader_cannot_write(self):
        with self.assertRaises(Denied): self.reader().check("POST","repos/"+REPO+"/git/blobs",{})
    def test_reader_cannot_read_vault(self):
        with self.assertRaises(Denied): self.reader().check("GET","repos/"+VAULT,None)
    def test_reader_cannot_read_actions_artifacts_in_pilot(self):
        with self.assertRaises(Denied): self.reader().check("GET","repos/"+REPO+"/actions/artifacts/123",None)
    def test_writer_cannot_patch_refs(self):
        with self.assertRaises(Denied): self.writer().check("PATCH","repos/"+VAULT+"/git/refs/heads/main",{})
    def test_writer_cannot_delete(self):
        with self.assertRaises(Denied): self.writer().check("DELETE","repos/"+VAULT+"/git/refs/heads/main",None)
    def test_writer_cannot_access_public_product(self):
        with self.assertRaises(Denied): self.writer().check("POST","repos/ClaudioHideki/jrc-conversas-lab2/git/blobs",{})
    def test_writer_only_new_run_bound_branch(self):
        self.writer().check("POST","repos/"+VAULT+"/git/refs",
                            {"ref":"refs/heads/codex/hosted-evidence-control-desk-100-1","sha":"b"*40})
    def test_writer_rejects_main_branch(self):
        with self.assertRaises(Denied): self.writer().check("POST","repos/"+VAULT+"/git/refs",{"ref":"refs/heads/main","sha":"b"*40})
    def test_writer_rejects_other_run(self):
        with self.assertRaises(Denied): self.writer().check("POST","repos/"+VAULT+"/git/refs",{"ref":"refs/heads/codex/hosted-evidence-control-desk-999-1","sha":"b"*40})
    def test_writer_rejects_wrong_commit_parent(self):
        with self.assertRaises(Denied): self.writer().check("POST","repos/"+VAULT+"/git/commits",
            {"parents":["f"*40],"message":"Preserve isolated validation evidence","tree":"b"*40})
    def test_writer_rejects_foreign_file_namespace(self):
        with self.assertRaises(Denied): self.writer().check("POST","repos/"+VAULT+"/git/trees",
            {"base_tree":"b"*40,"tree":[{"path":"outside/data.json","sha":"c"*40,"mode":"100644","type":"blob"}]})
    def test_writer_valid_tree(self):
        self.writer().check("POST","repos/"+VAULT+"/git/trees",
            {"base_tree":"b"*40,"tree":[{"path":"control-desk/100/1/report.json","sha":"c"*40,"mode":"100644","type":"blob"}]})
    def test_writer_duplicate_file_rejected(self):
        row={"path":"control-desk/100/1/report.json","sha":"c"*40,"mode":"100644","type":"blob"}
        with self.assertRaises(Denied): self.writer().check("POST","repos/"+VAULT+"/git/trees",{"base_tree":"b"*40,"tree":[row,row]})

if __name__ == "__main__": unittest.main()
