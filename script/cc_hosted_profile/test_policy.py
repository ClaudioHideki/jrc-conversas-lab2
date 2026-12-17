"""Portable security checks; synthetic data only, no filesystem or network operations."""
import copy,importlib.util,sys,unittest
from pathlib import Path
if "profile_policy"in sys.modules:policy=sys.modules["profile_policy"]
else:
    spec=importlib.util.spec_from_file_location("profile_policy",Path(__file__).with_name("policy.py"))
    policy=importlib.util.module_from_spec(spec);spec.loader.exec_module(policy)
def fixture():
    control={"version":1,"profile":policy.PROFILE_NAME,"enabled":True,
      "execution":{"repository":policy.PUBLIC_REPOSITORY,"repository_id":123,"profile_sha":"a"*40,"ref":"refs/heads/codex/synthetic-profile","actors":["synthetic-owner"]},
      "product":{"repository":policy.PUBLIC_REPOSITORY,"sha":"b"*40},"allowed_modes":["pilot"],
      "evidence":{"repository":"synthetic-archive/evidence","visibility":"private","public_artifacts":False,"include_credentials":False,"include_real_customer_data":False},
      "resources":{"initial_RAM_bytes":policy.MIN_RAM,"initial_disk_bytes":policy.MIN_DISK,"reserve_RAM_bytes":policy.RESERVE_RAM,"reserve_disk_bytes":policy.RESERVE_DISK},
      "worker":{"entrypoint":"worker.py","files":[{"path":"worker.py","sha256":"c"*64,"bytes":10}]},"publish_registry":False,"deploy":False,"merge":False}
    context={"GITHUB_ACTIONS":"true","RUNNER_ENVIRONMENT":"github-hosted","RUNNER_OS":"Linux","GITHUB_REPOSITORY":policy.PUBLIC_REPOSITORY,
      "GITHUB_REPOSITORY_ID":"123","GITHUB_EVENT_NAME":"workflow_dispatch","GITHUB_RUN_ATTEMPT":"1","GITHUB_ACTOR":"synthetic-owner",
      "GITHUB_REF":"refs/heads/codex/synthetic-profile","GITHUB_SHA":"a"*40,"EXPECTED_PROFILE_SHA":"a"*40,"EXPECTED_PRODUCT_SHA":"b"*40,"MODE":"pilot"}
    return control,context
class PublicBoundaryTests(unittest.TestCase):
    def setUp(self):self.control,self.context=fixture()
    def validate(self):return policy.validate_control(self.control,self.context,"synthetic-control/qa","d"*40)
    def reject(self):
        with self.assertRaises((policy.Denied,KeyError,TypeError)):self.validate()
    def test_valid_reviewed_pilot(self):self.assertIs(self.validate(),self.control)
    def test_disabled_by_default(self):self.control["enabled"]=False;self.reject()
    def test_unknown_profile(self):self.control["profile"]="other";self.reject()
    def test_non_GitHub_execution(self):self.context["GITHUB_ACTIONS"]="false";self.reject()
    def test_not_hosted(self):self.context["RUNNER_ENVIRONMENT"]="self-hosted";self.reject()
    def test_not_Linux(self):self.context["RUNNER_OS"]="Windows";self.reject()
    def test_wrong_public_repo(self):self.context["GITHUB_REPOSITORY"]="synthetic/other";self.reject()
    def test_wrong_repo_id(self):self.context["GITHUB_REPOSITORY_ID"]="999";self.reject()
    def test_no_fork_events(self):self.context["GITHUB_EVENT_NAME"]="pull_request";self.reject()
    def test_no_implicit_retries(self):self.context["GITHUB_RUN_ATTEMPT"]="2";self.reject()
    def test_unapproved_actor(self):self.context["GITHUB_ACTOR"]="other";self.reject()
    def test_main_not_profile_branch(self):self.context["GITHUB_REF"]="refs/heads/main";self.reject()
    def test_profile_SHA_mismatch(self):self.context["GITHUB_SHA"]="e"*40;self.reject()
    def test_product_SHA_mismatch(self):self.context["EXPECTED_PRODUCT_SHA"]="e"*40;self.reject()
    def test_mutable_ref_rejected(self):self.context["EXPECTED_PRODUCT_SHA"]="main";self.reject()
    def test_unapproved_mode(self):self.context["MODE"]="image";self.reject()
    def test_image_needs_real_gate_before_worker(self):
        self.context["MODE"]="image";self.control["allowed_modes"].append("image");self.reject()
    def test_public_evidence_rejected(self):self.control["evidence"]["repository"]=policy.PUBLIC_REPOSITORY;self.reject()
    def test_wrong_destination_visibility(self):self.control["evidence"]["visibility"]="public";self.reject()
    def test_public_artifact_fallback_rejected(self):self.control["evidence"]["public_artifacts"]=True;self.reject()
    def test_real_credentials_in_archive_rejected(self):self.control["evidence"]["include_credentials"]=True;self.reject()
    def test_real_customer_inputs_rejected(self):self.control["evidence"]["include_real_customer_data"]=True;self.reject()
    def test_memory_guard_cannot_be_lowered(self):self.control["resources"]["initial_RAM_bytes"]-=1;self.reject()
    def test_disk_guard_cannot_be_lowered(self):self.control["resources"]["initial_disk_bytes"]-=1;self.reject()
    def test_memory_reserve_preserved(self):self.control["resources"]["reserve_RAM_bytes"]-=1;self.reject()
    def test_disk_reserve_preserved(self):self.control["resources"]["reserve_disk_bytes"]-=1;self.reject()
    def test_registry_forbidden(self):self.control["publish_registry"]=True;self.reject()
    def test_deploy_forbidden(self):self.control["deploy"]=True;self.reject()
    def test_merge_forbidden(self):self.control["merge"]=True;self.reject()
    def test_duplicate_worker_files_rejected(self):self.control["worker"]["files"]*=2;self.reject()
    def test_unlisted_entrypoint_rejected(self):self.control["worker"]["entrypoint"]="other.py";self.reject()
    def test_changed_worker_digest_rejected(self):self.control["worker"]["files"][0]["sha256"]="not-a-hash";self.reject()
    def test_worker_path_traversal_rejected(self):self.control["worker"]["files"][0]["path"]="../escape";self.reject()
    def test_bad_paths(self):
        for value in["../a","/tmp/a",".","a/../b","a//b","a/","C:/data","a\\b",""]:
            with self.subTest(value=value),self.assertRaises(policy.Denied):policy.relative_path(value)
    def test_duplicate_JSON_keys_rejected(self):
        with self.assertRaises(policy.Denied):policy.unique_json('{"enabled":false,"enabled":true}')
    def test_private_repo_actual_visibility_required(self):
        with self.assertRaises(policy.Denied):policy.validate_private_destination({"private":False,"visibility":"public","full_name":"synthetic-archive/evidence","id":3},"synthetic-archive/evidence",3)
    def test_child_environment_strips_credentials(self):
        data={"PATH":"/usr/bin","GITHUB_RUN_ID":"123","GH_TOKEN":"synthetic-secret","CC_ARCHIVE_WRITE_TOKEN":"synthetic-writer","DATABASE_URL":"synthetic-private-db","ACTIONS_RUNTIME_TOKEN":"synthetic-runtime"}
        self.assertEqual(policy.clean_child_environment(data),{"PATH":"/usr/bin","GITHUB_RUN_ID":"123"})
    def test_private_archive_redacts_known_and_token_shapes(self):
        output=policy.sanitize(b"opaque-synthetic Bearer abcdef123 ghp_abcdefghijkl",["opaque-synthetic"])
        self.assertNotIn(b"opaque-synthetic",output);self.assertNotIn(b"abcdef123",output);self.assertNotIn(b"ghp_",output)
    def test_evidence_requires_no_sessions_or_env(self):
        for value in["session.private","trace.har.zip",".env","credential.json"]:
            with self.subTest(value=value),self.assertRaises(policy.Denied):policy.evidence_manifest({value:b"synthetic"})
    def test_independent_recovery_detects_changes(self):
        source={"reports/results.json":b'{"SYNTHETIC":true}'}
        manifest=policy.evidence_manifest(source)
        self.assertTrue(policy.verify_recovery(source,manifest))
        with self.assertRaises(policy.Denied):policy.verify_recovery({"reports/results.json":b"changed"},manifest)
    def test_recovery_missing_file_rejected(self):
        with self.assertRaises(policy.Denied):policy.verify_recovery({},{"a":{"bytes":1,"sha256":"0"*64}})
    def test_recovery_extra_file_rejected(self):
        with self.assertRaises(policy.Denied):policy.verify_recovery({"a":b"x","other":b"y"},{"a":{"bytes":1,"sha256":"0"*64}})
    def test_denial_message_never_echoes_private_input(self):
        self.context["GITHUB_REPOSITORY"]="synthetic-private/example"
        try:self.validate()
        except policy.Denied as error:self.assertEqual(str(error),"E_CONTEXT")
        else:self.fail("Expected denial")
if __name__=="__main__":unittest.main()
