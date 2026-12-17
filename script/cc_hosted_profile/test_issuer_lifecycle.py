"""Pure synthetic issuer lifecycle. No App keys and no live HTTP."""
import copy
import hashlib
import unittest
from datetime import datetime, timezone
from issuer_lifecycle import IssuerBlocked, IssuerHTTP, IssuerSession, external_only, token_response

NOW = "2026-12-17T12:00:00+00:00"
END = "2026-12-17T13:00:00+00:00"
DATE = "Thu, 17 Dec 2026 12:00:00 GMT"
def request(role="reader"):
    return {"role":role,"repository":"synthetic-owner/"+("qa" if role=="reader" else "evidence"),
            "repository_id":10 if role=="reader" else 20,"app_id":100 if role=="reader" else 200,
            "installation_id":1000 if role=="reader" else 2000,"owner_id":30,
            "registration_selected_repository_reviewed":True}
def response(role="reader"):
    row=request(role)
    return {"token":"ghs_"+"SYNTHETIC_NOT_REAL_"+role,
            "expires_at":END,"permissions":{"contents":"read" if role=="reader" else "write","metadata":"read"},
            "repositories":[{"id":row["repository_id"],"full_name":row["repository"],"private":True}]}

class FakeAPI:
    def __init__(self):
        self.calls=[];self.revoked=set();self.issue_count=0;self.role="reader";self.fail_writer=False
    def call(self,method,path,token,payload=None):
        self.calls.append((method,path,token,copy.deepcopy(payload)))
        self.role="writer" if "writer" in token else "reader"
        row=request(self.role); data=response(self.role)
        if method=="GET" and path=="app":
            return {"status":200,"body":{"id":row["app_id"],"owner":{"id":30},"permissions":data["permissions"]}}
        if method=="GET" and path.startswith("app/installations/"):
            return {"status":200,"body":{"id":row["installation_id"],"app_id":row["app_id"],
                    "repository_selection":"selected","account":{"id":30},"permissions":data["permissions"]}}
        if method=="POST":
            self.issue_count+=1
            if self.fail_writer and self.role=="writer":raise IssuerBlocked("SYNTHETIC_NETWORK_UNKNOWN")
            return {"status":201,"body":data,"date":DATE}
        if method=="DELETE":
            self.revoked.add(token)
            return {"status":204,"body":{}}
        if method=="GET" and path.startswith("installation/repositories"):
            if token in self.revoked:return {"status":401,"body":{}}
            return {"status":200,"body":{"total_count":1,"repositories":data["repositories"]}}
        raise AssertionError("Unexpected synthetic request")

class IssuerTests(unittest.TestCase):
    def test_real_GitHub_runner_context_denied(self):
        with self.assertRaises(IssuerBlocked):external_only({"GITHUB_ACTIONS":"true"})
    def test_runner_metadata_alone_denied(self):
        with self.assertRaises(IssuerBlocked):external_only({"RUNNER_ENVIRONMENT":"github-hosted"})
    def test_runtime_token_denied(self):
        with self.assertRaises(IssuerBlocked):external_only({"ACTIONS_RUNTIME_TOKEN":"synthetic"})
    def test_outside_runner_allowed(self):external_only({})
    def test_valid_issuance_receipt_has_no_token_value(self):
        value=token_response(response(),request(),NOW)
        self.assertNotIn("token",value)
        self.assertEqual(value["token_sha256"],hashlib.sha256(response()["token"].encode()).hexdigest())
    def test_extra_permissions_denied(self):
        data=response();data["permissions"]["administration"]="read"
        with self.assertRaises(IssuerBlocked):token_response(data,request(),NOW)
    def test_extra_repository_denied(self):
        data=response();data["repositories"].append({"id":999,"full_name":"synthetic-owner/other","private":True})
        with self.assertRaises(IssuerBlocked):token_response(data,request(),NOW)
    def test_more_than_hour_denied(self):
        data=response();data["expires_at"]="2026-12-17T13:00:01+00:00"
        with self.assertRaises(IssuerBlocked):token_response(data,request(),NOW)
    def test_wrong_private_repo_denied(self):
        data=response();data["repositories"][0]["private"]=False
        with self.assertRaises(IssuerBlocked):token_response(data,request(),NOW)
    def test_Personal_token_denied(self):
        data=response();data["token"]="ghp_"+"SYNTHETIC"
        with self.assertRaises(IssuerBlocked):token_response(data,request(),NOW)
    def test_exact_scopes_and_no_automatic_renewal(self):
        api=FakeAPI();session=IssuerSession(api,environment={})
        session.issue(request(),"SYNTHETIC_APP_JWT_reader")
        issued=[x for x in api.calls if x[0]=="POST"]
        self.assertEqual(len(issued),1)
        self.assertEqual(issued[0][3],{"repository_ids":[10],"permissions":{"contents":"read"}})
        with self.assertRaises(IssuerBlocked):session.issue(request(),"SYNTHETIC_APP_JWT_reader")
        self.assertEqual(api.issue_count,1)
    def test_two_distinct_apps_and_independent_issuer_revocation(self):
        api=FakeAPI();session=IssuerSession(api,environment={})
        for role in ["reader","writer"]:session.issue(request(role),"SYNTHETIC_APP_JWT_"+role)
        proof=session.revoke_all()
        self.assertTrue(proof["all_issuer_revoked"])
        self.assertEqual(proof["owner"],"external_issuer")
        self.assertTrue(all(x["revoke_http"]==204 and x["probe_http"]==401 for x in proof["tokens"].values()))
        self.assertNotIn("ghs_",str(proof))
    def test_ambiguous_second_issue_is_not_retried_and_known_token_can_be_revoked(self):
        api=FakeAPI();api.fail_writer=True;session=IssuerSession(api,environment={})
        session.issue(request(),"SYNTHETIC_APP_JWT_reader")
        with self.assertRaises(IssuerBlocked):session.issue(request("writer"),"SYNTHETIC_APP_JWT_writer")
        with self.assertRaises(IssuerBlocked):session.issue(request("writer"),"SYNTHETIC_APP_JWT_writer")
        self.assertEqual(api.issue_count,2)
        proof=session.revoke_all()
        self.assertTrue(proof["tokens"]["reader"]["issuer_revoked"])
        self.assertFalse(proof["all_issuer_revoked"])
    def test_manual_registration_review_required(self):
        api=FakeAPI();session=IssuerSession(api,environment={});row=request()
        row["registration_selected_repository_reviewed"]=False
        with self.assertRaises(IssuerBlocked):session.issue(row,"SYNTHETIC_APP_JWT_reader")
        self.assertEqual(len(api.calls),0)
    def test_session_serialization_refused(self):
        session=IssuerSession(FakeAPI(),environment={})
        with self.assertRaises(IssuerBlocked):session.__getstate__()
        self.assertEqual(repr(session),"<IssuerSession redacted>")
    def test_HTTP_client_denies_admin_and_secret_endpoints(self):
        for path in ["repos/synthetic-owner/qa/actions/secrets","repos/synthetic-owner/qa/collaborators"]:
            with self.assertRaises(IssuerBlocked):IssuerHTTP().call("PUT",path,"SYNTHETIC")
    def test_failed_revoke_does_not_count_as_complete(self):
        class Fail(FakeAPI):
            def call(self,method,path,token,payload=None):
                if method=="DELETE":return {"status":503,"body":{}}
                return super().call(method,path,token,payload)
        api=Fail();session=IssuerSession(api,environment={})
        for role in ["reader","writer"]:session.issue(request(role),"SYNTHETIC_APP_JWT_"+role)
        self.assertFalse(session.revoke_all()["all_issuer_revoked"])
    def test_already_invalidated_by_worker_is_not_claimed_as_revoked_by_issuer(self):
        class Already(FakeAPI):
            def call(self,method,path,token,payload=None):
                if method=="DELETE":return {"status":401,"body":{}}
                return super().call(method,path,token,payload)
        api=Already();session=IssuerSession(api,environment={})
        for role in ["reader","writer"]:session.issue(request(role),"SYNTHETIC_APP_JWT_"+role)
        self.assertFalse(session.revoke_all()["all_issuer_revoked"])

if __name__=="__main__":unittest.main()
