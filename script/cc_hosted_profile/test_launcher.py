"""Synthetic admission/report checks. No worker execution, filesystem, or network."""
import copy
import io
from types import SimpleNamespace
import sys
import unittest
from unittest.mock import patch
if "profile_launcher" in sys.modules:
    launcher = sys.modules["profile_launcher"]
else:
    import launcher

def report():
    return {"summary": {"example_count": 16, "failure_count": 0, "pending_count": 0,
                        "errors_outside_of_examples_count": 0},
            "examples": [{"id": "synthetic-" + str(i), "full_description": "synthetic example " + str(i),
                          "status": "passed"} for i in range(16)]}

def expected():
    return ["synthetic example " + str(i) for i in range(16)]

def environment():
    return {"GITHUB_ACTIONS": "true", "RUNNER_ENVIRONMENT": "github-hosted", "RUNNER_OS": "Linux",
            "GITHUB_REPOSITORY": launcher.PUBLIC, "GITHUB_EVENT_NAME": "workflow_dispatch",
            "GITHUB_RUN_ATTEMPT": "1"}

class LauncherTests(unittest.TestCase):
    def test_positive_sixteen_accepted(self):
        launcher.native_report(report(), expected())

    def test_zero_examples_denied(self):
        row = report(); row["summary"]["example_count"] = 0; row["examples"] = []
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_pending_denied(self):
        row = report(); row["summary"]["pending_count"] = 1
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_failure_denied(self):
        row = report(); row["summary"]["failure_count"] = 1
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_outside_error_denied(self):
        row = report(); row["summary"]["errors_outside_of_examples_count"] = 1
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_nonpassed_row_denied_even_with_zero_summary(self):
        row = report(); row["examples"][0]["status"] = "pending"
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_duplicate_id_denied(self):
        row = report(); row["examples"][1]["id"] = row["examples"][0]["id"]
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_wrong_identity_denied(self):
        row = report(); row["examples"][0]["full_description"] = "unrelated synthetic example"
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_missing_case_denied(self):
        row = report(); row["examples"].pop()
        with self.assertRaises(launcher.Denied): launcher.native_report(row, expected())

    def test_duplicate_expectation_denied(self):
        values = expected(); values[0] = values[1]
        with self.assertRaises(launcher.Denied): launcher.native_report(report(), values)

    def test_hosted_linux_allowed(self):
        with patch.object(launcher.sys, "platform", "linux"): launcher.require_hosted(environment())

    def test_windows_denied(self):
        with patch.object(launcher.sys, "platform", "win32"), self.assertRaises(launcher.Denied):
            launcher.require_hosted(environment())

    def test_private_repo_denied_for_public_execution_context(self):
        values = environment(); values["GITHUB_REPOSITORY"] = "synthetic-private/project"
        with patch.object(launcher.sys, "platform", "linux"), self.assertRaises(launcher.Denied):
            launcher.require_hosted(values)

    def test_self_hosted_denied(self):
        values = environment(); values["RUNNER_ENVIRONMENT"] = "self-hosted"
        with patch.object(launcher.sys, "platform", "linux"), self.assertRaises(launcher.Denied):
            launcher.require_hosted(values)

    def test_pull_request_denied(self):
        values = environment(); values["GITHUB_EVENT_NAME"] = "pull_request"
        with patch.object(launcher.sys, "platform", "linux"), self.assertRaises(launcher.Denied):
            launcher.require_hosted(values)

    def test_second_attempt_denied(self):
        values = environment(); values["GITHUB_RUN_ATTEMPT"] = "2"
        with patch.object(launcher.sys, "platform", "linux"), self.assertRaises(launcher.Denied):
            launcher.require_hosted(values)

    def test_worker_secrets_not_in_child(self):
        values = environment(); values.update(CC_PRIVATE_READ_TOKEN="synthetic-reader", CC_ARCHIVE_WRITE_TOKEN="synthetic-writer",
                                               GH_TOKEN="synthetic-other-token", DATABASE_URL="synthetic-forbidden")
        clean = launcher.clean_child_environment(values)
        self.assertFalse(any("TOKEN" in key or key == "DATABASE_URL" for key in clean))
        self.assertEqual(clean["GITHUB_REPOSITORY"], launcher.PUBLIC)


    def test_composite_reports_preserve_all_examples(self):
        row = report()
        for item in row["examples"]: item["file_path"] = "./spec/synthetic_security_spec.rb"
        row["examples"].append({"id": "other", "full_description": "synthetic unaffected", "status": "passed",
                                 "file_path": "./spec/synthetic_other_spec.rb"})
        row["summary"]["example_count"] = 17
        launcher.native_report(row, expected(), "spec/synthetic_security_spec.rb")

    def test_failure_outside_security_subset_still_denied(self):
        row = report()
        for item in row["examples"]: item["file_path"] = "./spec/synthetic_security_spec.rb"
        row["examples"].append({"id": "other", "full_description": "synthetic unaffected", "status": "failed",
                                 "file_path": "./spec/synthetic_other_spec.rb"})
        row["summary"]["example_count"] = 17
        with self.assertRaises(launcher.Denied):
            launcher.native_report(row, expected(), "spec/synthetic_security_spec.rb")

    def test_main_advance_denied(self):
        client = SimpleNamespace(request=lambda *args: {"object": {"sha": "f" * 40}})
        control = {"source_lineage": {"main_sha": "a" * 40, "product_branch": "codex/synthetic"},
                   "product": {"sha": "b" * 40}}
        with self.assertRaises(launcher.Denied): launcher.public_refs(control, client)

    def test_both_refs_confirmed(self):
        calls = []
        def request(*args):
            calls.append(args)
            return {"object": {"sha": ("a" if args[1].endswith("/main") else "b") * 40}}
        control = {"source_lineage": {"main_sha": "a" * 40, "product_branch": "codex/synthetic"},
                   "product": {"sha": "b" * 40}}
        launcher.public_refs(control, SimpleNamespace(request=request))
        self.assertEqual(len(calls), 2)

    def test_preflight_low_ram_never_starts_child(self):
        guard = SimpleNamespace(starting_memory_reason=lambda available, starting: "low")
        limits = SimpleNamespace(resource_reason=lambda *args, **kwargs: None)
        with patch.object(launcher.subprocess, "Popen") as start, self.assertRaises(launcher.Denied):
            launcher.supervise([], None, {}, None, lambda: {"ram_available": 1, "disk_free": 10 ** 11},
                               guard, limits, 10)
        start.assert_not_called()

    def test_normal_worker_exit_does_not_signal_any_process(self):
        guard = SimpleNamespace(starting_memory_reason=lambda *args: None)
        limits = SimpleNamespace(resource_reason=lambda *args, **kwargs: None)
        process = SimpleNamespace(poll=lambda: 0, returncode=0)
        output = SimpleNamespace(open=lambda mode: io.BytesIO())
        with patch.object(launcher.subprocess, "Popen", return_value=process) as start, patch.object(launcher.os, "killpg", create=True) as kill:
            result = launcher.supervise(["synthetic"], None, {}, output,
                                        lambda: {"ram_available": 10 ** 10, "disk_free": 10 ** 11},
                                        guard, limits, 10)
        self.assertEqual(result["exit"], 0); kill.assert_not_called()
        self.assertTrue(start.call_args.kwargs["start_new_session"])
        self.assertTrue(start.call_args.kwargs["close_fds"])

    def test_reserve_stops_only_owned_group(self):
        guard = SimpleNamespace(starting_memory_reason=lambda *args: None)
        limits = SimpleNamespace(resource_reason=lambda disk, ram, starting=False: None if starting else "reserve")
        class Process:
            pid = 12345
            returncode = None
            def poll(self): return self.returncode
            def wait(self, timeout): self.returncode = -15
        process = Process()
        output = SimpleNamespace(open=lambda mode: io.BytesIO())
        with patch.object(launcher.subprocess, "Popen", return_value=process), patch.object(launcher.os, "killpg", create=True) as kill:
            result = launcher.supervise(["synthetic"], None, {}, output,
                                        lambda: {"ram_available": 10 ** 10, "disk_free": 10 ** 11},
                                        guard, limits, 10)
        kill.assert_called_once_with(process.pid, launcher.signal.SIGTERM)
        self.assertEqual(result["stopped"], "E_RESOURCES")

    def test_unbounded_worker_timeout_denied(self):
        with self.assertRaises(launcher.Denied):
            launcher.supervise([], None, {}, None, None, None, None, 5401)

if __name__ == "__main__":
    unittest.main()
