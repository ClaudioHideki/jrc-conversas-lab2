"""Synthetic HTTP and credential lifecycle. No real requests or token revocation."""
import io
import os
import unittest
from types import SimpleNamespace
from unittest.mock import patch
from urllib.error import HTTPError
import launcher
import transport
from policy import Denied

TOKEN = "ghs_" + "SYNTHETIC_REVIEW_ONLY"
class Response:
    def __init__(self, status=204, data=b"{}"): self.status,self.data=status,data
    def read(self, size): return self.data
    def __enter__(self): return self
    def __exit__(self,*args): return False

class LifecycleTests(unittest.TestCase):
    def test_revocation_and_independent_401(self):
        calls=[]
        class Opener:
            def open(self,request,timeout):
                calls.append(request)
                if request.get_method()=="DELETE": return Response()
                raise HTTPError(request.full_url,401,"rejected",{},None)
        with patch.object(transport.urllib.request,"build_opener",return_value=Opener()):
            self.assertTrue(transport.revoke_installation_token(TOKEN))
        self.assertEqual([r.get_method() for r in calls],["DELETE","GET"])
        self.assertTrue(calls[0].full_url.endswith("/installation/token"))

    def test_revoked_token_still_accepted_is_failure(self):
        with patch.object(transport.urllib.request,"build_opener",
                          return_value=SimpleNamespace(open=lambda *args,**kwargs:Response())):
            self.assertFalse(transport.revoke_installation_token(TOKEN))

    def test_revocation_failure_does_not_retry(self):
        calls=[]
        class Opener:
            def open(self,request,timeout):
                calls.append(request)
                raise HTTPError(request.full_url,503,"synthetic failure",{},None)
        with patch.object(transport.urllib.request,"build_opener",return_value=Opener()):
            self.assertFalse(transport.revoke_installation_token(TOKEN))
        self.assertEqual(len(calls),1)

    def test_classic_PAT_is_not_used_for_revocation(self):
        with patch.object(transport.urllib.request,"build_opener") as start:
            self.assertFalse(transport.revoke_installation_token("ghp_"+"SYNTHETIC"))
        start.assert_not_called()

    def test_public_refs_never_receive_authorization(self):
        requests=[]
        class Opener:
            def open(self,request,timeout):
                requests.append(request); return Response(200,b"{}")
        with patch.object(transport.urllib.request,"build_opener",return_value=Opener()):
            transport.PublicReadOnly().request("GET","repos/ClaudioHideki/jrc-conversas-lab2/git/ref/heads/main")
        self.assertFalse(requests[0].has_header("Authorization"))

    def test_public_client_cannot_read_private_repository(self):
        with self.assertRaises(Denied):
            transport.PublicReadOnly().request("GET","repos/synthetic-private/qa")

    def test_public_client_cannot_write(self):
        with self.assertRaises(Denied):
            transport.PublicReadOnly().request("POST","repos/ClaudioHideki/jrc-conversas-lab2/git/refs",{})

    def test_private_reader_cannot_follow_redirect(self):
        class Opener:
            def open(self,request,timeout):
                raise HTTPError(request.full_url,302,"redirect",{"Location":"https://synthetic.invalid"},None)
        with patch.object(transport.urllib.request,"build_opener",return_value=Opener()), patch.object(
                transport.urllib.request,"urlopen") as second, self.assertRaises(Denied):
            transport.Client(TOKEN,"synthetic-private/qa").request("GET","repos/synthetic-private/qa")
        second.assert_not_called()

    def test_live_token_repository_scope_is_checked(self):
        data=b'{"total_count":1,"repositories":[{"id":12,"full_name":"synthetic-private/qa","private":true}]}'
        with patch.object(transport.urllib.request,"build_opener",
                          return_value=SimpleNamespace(open=lambda *args,**kwargs:Response(200,data))):
            transport.Client(TOKEN,"synthetic-private/qa").verify_repository("synthetic-private/qa",12)

    def test_live_token_scope_expansion_fails(self):
        data=b'{"total_count":2,"repositories":[]}'
        with patch.object(transport.urllib.request,"build_opener",
                          return_value=SimpleNamespace(open=lambda *args,**kwargs:Response(200,data))), self.assertRaises(Denied):
            transport.Client(TOKEN,"synthetic-private/qa").verify_repository("synthetic-private/qa",12)

    def context(self):
        return {"GITHUB_ACTIONS":"true","RUNNER_ENVIRONMENT":"github-hosted","RUNNER_OS":"Linux",
                "GITHUB_REPOSITORY":"ClaudioHideki/jrc-conversas-lab2","GITHUB_EVENT_NAME":"workflow_dispatch",
                "GITHUB_RUN_ATTEMPT":"1","GITHUB_REF":"refs/heads/codex/control-desk-private-evidence-pilot",
                "CC_PRIVATE_READ_TOKEN":TOKEN,"CC_ARCHIVE_WRITE_TOKEN":TOKEN+"SECOND"}

    def test_both_tokens_revoked_after_worker_failure(self):
        seen=[]
        def body(): raise RuntimeError("synthetic failure")
        def revoke(token): seen.append(token); return True
        with patch.dict(os.environ,self.context(),clear=True), patch.object(launcher.sys,"platform","linux"), patch.object(
                launcher,"revoke_installation_token",side_effect=revoke), patch("sys.stdout",new_callable=io.StringIO), self.assertRaises(RuntimeError):
            launcher.authorized_run(body)
        self.assertEqual(seen,[TOKEN,TOKEN+"SECOND"])

    def test_second_revocation_attempted_when_first_fails(self):
        seen=[]
        def revoke(token): seen.append(token); return len(seen)>1
        with patch.dict(os.environ,self.context(),clear=True), patch.object(launcher.sys,"platform","linux"), patch.object(
                launcher,"revoke_installation_token",side_effect=revoke), self.assertRaises(Denied):
            launcher.authorized_run(lambda:None)
        self.assertEqual(len(seen),2)

    def test_wrong_branch_cannot_load_tokens_or_run(self):
        values=self.context(); values["GITHUB_REF"]="refs/heads/main"
        with patch.dict(os.environ,values,clear=True), patch.object(launcher.sys,"platform","linux"), patch.object(
                launcher,"revoke_installation_token") as revoke, self.assertRaises(Denied):
            launcher.authorized_run(lambda:None)
        revoke.assert_not_called()

if __name__ == "__main__": unittest.main()
