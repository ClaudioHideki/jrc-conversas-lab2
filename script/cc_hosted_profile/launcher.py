"""Hosted private-evidence supervisor. Operational execution requires private admission."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile
import time
from access_review import environment_policy, normalized_review, token_receipt
import urllib.request
from policy import Denied, clean_child_environment, require, relative_path, repository, sha, unique_json, validate_control, validate_private_destination
from transport import Client, PublicReadOnly, revoke_installation_token, archive, prepare_evidence, private_tree, read_path, read_worker, recover_artifact

PUBLIC = "ClaudioHideki/jrc-conversas-lab2"
REFERENCE = "06cadd75e9804f7aa38a8594146650d36d3ad837"
REFERENCE_PRODUCT = "5640793988fbf63ac46b0db3466722fc650f0d01"
CAPACITY_FILES = [
    (REFERENCE, ".github/runtime_build/guard.py", "4ef817b48c81de8659bb7e92bdfe909ca67977056abf147673db91761fe1938d"),
    (REFERENCE_PRODUCT, "script/jrc_ag_guarded_frontend_build.py",
     "18fa3a0e7af674e78e59cda0815805f65c88072dbfb80e6a327c87cf5f84e2c4"),
]


def require_hosted(env):
    require(sys.platform == "linux" and env.get("GITHUB_ACTIONS") == "true"
            and env.get("RUNNER_ENVIRONMENT") == "github-hosted" and env.get("RUNNER_OS") == "Linux"
            and env.get("GITHUB_REPOSITORY") == PUBLIC
            and env.get("GITHUB_EVENT_NAME") == "workflow_dispatch"
            and env.get("GITHUB_RUN_ATTEMPT") == "1", "E_CONTEXT")


def native_report(report, expected_descriptions, file_path=None):
    require(isinstance(expected_descriptions, list) and expected_descriptions
            and len(expected_descriptions) == len(set(expected_descriptions)), "E_NATIVE")
    summary = report["summary"]
    examples = report["examples"]
    require(type(summary["example_count"]) is int and summary["example_count"] == len(examples)
            and summary["example_count"] > 0 and summary["failure_count"] == summary["pending_count"]
            == summary["errors_outside_of_examples_count"] == 0, "E_NATIVE")
    require(len({row["id"] for row in examples}) == len(examples)
            and all(row["status"] == "passed" for row in examples), "E_NATIVE")
    selected = examples if file_path is None else [
        row for row in examples if row["file_path"].removeprefix("./") == relative_path(file_path)
    ]
    require(len(selected) == len(expected_descriptions)
            and {row["full_description"] for row in selected} == set(expected_descriptions), "E_NATIVE")


def public_refs(control, reader):
    lineage = control["source_lineage"]
    for branch, expected in [("main", lineage["main_sha"]),
                             (lineage["product_branch"], control["product"]["sha"])]:
        require(branch == "main" or branch.startswith("codex/"), "E_IDENTITY")
        require(re.fullmatch("[A-Za-z0-9_./-]+", branch) is not None and ".." not in branch, "E_IDENTITY")
        value = reader.request("GET", "repos/" + PUBLIC + "/git/ref/heads/" + branch)
        require(value["object"]["sha"] == sha(expected), "E_PUBLIC_REF")


def within(root, relative):
    relative_path(relative)
    target = root / relative
    require(not target.is_symlink() and target.resolve().is_relative_to(root.resolve()), "E_PATH")
    return target


def load_guard(root):
    reference = root / "capacity"
    for commit, path, digest in CAPACITY_FILES:
        url = f"https://raw.githubusercontent.com/{PUBLIC}/{commit}/{path}"
        with urllib.request.urlopen(url, timeout=30) as response:
            body = response.read(100_001)
            require(response.url == url and len(body) <= 100_000
                    and hashlib.sha256(body).hexdigest() == digest, "E_RESOURCES")
        target = reference / (path if commit == REFERENCE else "product/" + path)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(body)
    spec = importlib.util.spec_from_file_location("preserved_capacity_guard", reference / ".github/runtime_build/guard.py")
    guard = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(guard)
    limits = guard.limits()
    require(limits.STOP_RAM == 750 * 1024 ** 2 and limits.STOP_DISK == 750_000_000, "E_RESOURCES")
    return guard, limits


def supervise(command, work, environment, output, sample, guard, limits, timeout):
    require(type(timeout) is int and 0 < timeout <= 5400, "E_CONTROL")
    initial = sample()
    require(guard.starting_memory_reason(initial["ram_available"], True) is None
            and limits.resource_reason(initial["disk_free"], initial["ram_available"], starting=True) is None, "E_RESOURCES")
    started = time.monotonic()
    process = None
    stopped = None
    minimum_memory, minimum_disk = initial["ram_available"], initial["disk_free"]
    with output.open("wb") as capture:
        try:
            process = subprocess.Popen(command, cwd=work, env=environment, stdin=subprocess.DEVNULL,
                                       stdout=capture, stderr=subprocess.STDOUT, start_new_session=True, close_fds=True)
            while process.poll() is None:
                current = sample()
                minimum_memory = min(minimum_memory, current["ram_available"])
                minimum_disk = min(minimum_disk, current["disk_free"])
                reason = limits.resource_reason(current["disk_free"], current["ram_available"], starting=False)
                if reason is not None or time.monotonic() - started > timeout:
                    stopped = "E_RESOURCES" if reason else "E_TIMEOUT"
                    break
                time.sleep(2)
        finally:
            if process is not None and process.poll() is None:
                # This process group was created above; no host/container-wide operations.
                os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait(timeout=5)
    require(process is not None, "E_WORKER")
    return {"exit": process.returncode, "stopped": stopped, "minimum_memory": minimum_memory,
            "minimum_disk": minimum_disk, "seconds": round(time.monotonic() - started, 3)}


def run():
    require_hosted(os.environ)
    private_repo = repository(os.environ["CC_PRIVATE_REPOSITORY"])
    private_sha = sha(os.environ["CC_PRIVATE_SHA"])
    private_id = int(os.environ["CC_PRIVATE_REPOSITORY_ID"])
    reader_token = os.environ["CC_PRIVATE_READ_TOKEN"]
    writer_token = os.environ["CC_ARCHIVE_WRITE_TOKEN"]
    require(os.environ["MODE"] == "pilot", "E_MODE")
    public = PublicReadOnly()
    env_path = "repos/" + PUBLIC + "/environments/control-desk-private-evidence"
    environment_policy(normalized_review(public.request("GET", env_path)),
                       public.request("GET", env_path + "/deployment-branch-policies"),
                       int(os.environ["CC_REQUIRED_REVIEWER_ID"]))
    token_receipt(unique_json(os.environ["CC_READ_TOKEN_RECEIPT"]), reader_token,
                  private_repo, private_id, "reader", time.time())
    reader = Client(reader_token, private_repo, "reader")
    reader.verify_repository(private_repo, private_id)
    tree = private_tree(reader, private_repo, private_id, private_sha)
    control = unique_json(read_path(reader, private_repo, tree, "profiles/hosted_public/control.json"))
    validate_control(control, os.environ, private_repo, private_sha)
    # Initial activation is deliberately limited; browser/image require a later reviewed handler.
    require(os.environ["MODE"] == "pilot", "E_MODE")
    evidence = control["evidence"]
    require(not control.get("proofs"), "E_PILOT_SCOPE")
    require(control["worker"]["timeout_seconds"] <= 120, "E_PILOT_SCOPE")
    token_receipt(unique_json(os.environ["CC_WRITE_TOKEN_RECEIPT"]), writer_token,
                  evidence["repository"], evidence["repository_id"], "writer", time.time())
    prefix = "control-desk/" + os.environ["GITHUB_RUN_ID"] + "/" + os.environ["GITHUB_RUN_ATTEMPT"]
    writer = Client(writer_token, evidence["repository"], "writer", prefix, evidence["base_commit"])
    writer.verify_repository(evidence["repository"], evidence["repository_id"])
    validate_private_destination(writer.request("GET", "repos/" + evidence["repository"]),
                                 evidence["repository"], evidence["repository_id"])
    private_tree(writer, evidence["repository"], evidence["repository_id"], sha(evidence["base_commit"]))
    require(control["synthetic_only"] is True and control["external_operations"] is False, "E_CONTROL")
    public_refs(control, public)
    worker = read_worker(reader, private_repo, tree, control["worker"]["files"])
    root = Path(tempfile.mkdtemp(prefix="cc-owned-profile-", dir=os.environ["RUNNER_TEMP"]))
    os.chmod(root, 0o700)
    guard, limits = load_guard(root)
    private_root = root / "worker"; private_root.mkdir(mode=0o700)
    output = root / "output"; output.mkdir(mode=0o700)
    proofs = root / "proofs"; proofs.mkdir(mode=0o700)
    for name, body in worker.items():
        target = within(private_root, name)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(body)
    require(len(control.get("proofs", [])) <= 10, "E_CONTROL")
    verified = []
    for index, proof in enumerate(control.get("proofs", [])):
        require(proof["repository"] == private_repo, "E_PROOF")
        body, metadata = recover_artifact(reader, proof)
        path = proofs / (str(index) + ".zip"); path.write_bytes(body)
        verified.append({"artifact": proof, "metadata": metadata, "local_file": path.name})
    (proofs / "index.json").write_text(json.dumps(verified))
    (root / "control.json").write_text(json.dumps(control))
    environment = clean_child_environment(os.environ)
    environment.update(CC_OWNED_ROOT=str(root), CC_WORKER_ROOT=str(private_root),
                       CC_PROOF_CACHE=str(proofs), CC_OUTPUT=str(output),
                       CC_CONTROL=str(root / "control.json"), PYTHONDONTWRITEBYTECODE="1")
    command = [sys.executable, "-B", str(within(private_root, control["worker"]["entrypoint"]))]
    result = supervise(command, private_root, environment, root / "captured.log",
                       lambda: guard.effective_sample(limits), guard, limits,
                       control["worker"]["timeout_seconds"])
    # Worker messages never reach the public console; even failures are archived privately.
    files = {"worker.log": (root / "captured.log").read_bytes() or b"[no stdout]",
             "supervisor.json": json.dumps(result, sort_keys=True).encode()}
    completed = result["exit"] == 0 and result["stopped"] is None
    try:
        index = unique_json((output / "evidence-index.json").read_bytes())
        require(isinstance(index, list) and len(index) <= 395 and len(index) == len(set(index)), "E_EVIDENCE")
        for name in index:
            target = within(output, name)
            require(target.is_file() and target.stat().st_size <= 20 * 1024 ** 2, "E_EVIDENCE")
            files["reports/" + name] = target.read_bytes()
        if os.environ["MODE"] == "native":
            reports = control["native_reports"]
            require(isinstance(reports, list) and reports and any(
                row["security16"] is True and len(row["descriptions"]) == 16 for row in reports), "E_NATIVE")
            for row in reports:
                require(row["path"] in index, "E_NATIVE")
                native_report(unique_json(files["reports/" + row["path"]]), row["descriptions"], row.get("file_path"))
    except Exception:
        completed = False
        files["validation.txt"] = b"E_REPORT_VALIDATION"
    public_refs(control, public)
    files = prepare_evidence(files, [reader_token, writer_token])
    identity = {"execution_repository": PUBLIC, "profile_sha": os.environ["GITHUB_SHA"],
                "product_sha": control["product"]["sha"], "worker_sha": private_sha,
                "run_id": os.environ["GITHUB_RUN_ID"], "attempt": 1,
                "mode": os.environ["MODE"], "passed": completed,
                "public_artifacts": False, "build_executed": False}
    prefix = "control-desk/" + os.environ["GITHUB_RUN_ID"] + "/" + os.environ["GITHUB_RUN_ATTEMPT"]
    receipt = archive(writer, evidence["repository"], evidence["repository_id"], evidence["base_commit"],
                      prefix, files, identity)
    require(receipt["verified"] is True, "E_RECOVERY")
    require(completed, "E_WORKER")


def authorized_run(body=None):
    require_hosted(os.environ)
    require(os.environ["GITHUB_REF"] == "refs/heads/codex/control-desk-private-evidence-pilot", "E_CONTEXT")
    tokens = [os.environ["CC_PRIVATE_READ_TOKEN"], os.environ["CC_ARCHIVE_WRITE_TOKEN"]]
    try:
        (body or run)()
    finally:
        # Attempt both revocations even if one fails. Hard runner cancellation
        # still requires the issuer's external revocation runbook.
        revoked = [revoke_installation_token(token) for token in tokens]
        require(all(revoked), "E_TOKEN_REVOCATION")
        print("CC_PRIVATE_CREDENTIALS_INVALIDATED")


if __name__ == "__main__":
    try:
        authorized_run()
        print("CC_PRIVATE_PROFILE_PASSED")
    except Exception:
        print("CC_PRIVATE_PROFILE_FAILED", file=sys.stderr)
        raise SystemExit(1) from None
