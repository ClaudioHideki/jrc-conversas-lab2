"""Capacity-only validation. This module never loads private control or runs a build."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import sys
import tempfile
import time
import urllib.request

PUBLIC_REPOSITORY = "ClaudioHideki/jrc-conversas-lab2"
CAPACITY_REFERENCE = "06cadd75e9804f7aa38a8594146650d36d3ad837"
PRODUCT_REFERENCE = "5640793988fbf63ac46b0db3466722fc650f0d01"
FILES = [
    (CAPACITY_REFERENCE, ".github/runtime_build/guard.py", "4ef817b48c81de8659bb7e92bdfe909ca67977056abf147673db91761fe1938d"),
    (PRODUCT_REFERENCE, "script/jrc_ag_guarded_frontend_build.py",
     "18fa3a0e7af674e78e59cda0815805f65c88072dbfb80e6a327c87cf5f84e2c4"),
]


def environment_ok(env, expected_sha):
    return (
        sys.platform == "linux"
        and env.get("GITHUB_ACTIONS") == "true"
        and env.get("RUNNER_ENVIRONMENT") == "github-hosted"
        and env.get("GITHUB_REPOSITORY") == PUBLIC_REPOSITORY
        and env.get("GITHUB_REF") == "refs/heads/codex/control-desk-ci-preparation-20261217"
        and env.get("GITHUB_EVENT_NAME") == "workflow_dispatch"
        and env.get("GITHUB_RUN_ATTEMPT") == "1"
        and len(expected_sha) == 40
        and all(c in "0123456789abcdef" for c in expected_sha)
        and env.get("GITHUB_SHA") == expected_sha
    )


def capacity(expected_sha):
    if not environment_ok(os.environ, expected_sha):
        raise RuntimeError("E_CAPACITY_IDENTITY")
    with tempfile.TemporaryDirectory(prefix="public-capacity-", dir=os.environ["RUNNER_TEMP"]) as root:
        reference = Path(root)
        for commit, path, digest in FILES:
            url = f"https://raw.githubusercontent.com/{PUBLIC_REPOSITORY}/{commit}/{path}"
            with urllib.request.urlopen(url, timeout=30) as response:
                body = response.read(100_001)
                if response.url != url:
                    raise RuntimeError("E_CAPACITY_SOURCE")
            if len(body) > 100_000 or hashlib.sha256(body).hexdigest() != digest:
                raise RuntimeError("E_CAPACITY_SOURCE")
            target = (reference / path) if commit == CAPACITY_REFERENCE else (reference / "product" / path)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(body)
        spec = importlib.util.spec_from_file_location(
            "approved_capacity_guard", reference / ".github/runtime_build/guard.py"
        )
        guard = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(guard)
        original = guard.limits()
        samples = []
        for index in range(3):
            sample = guard.effective_sample(original)
            if (guard.starting_memory_reason(sample["ram_available"], True) is not None
                    or original.resource_reason(sample["disk_free"], sample["ram_available"], starting=True) is not None):
                raise RuntimeError("E_CAPACITY_RESERVE")
            samples.append({key: sample[key] for key in
                            ("ram_available", "physical_ram_available", "disk_free")})
            if index < 2:
                time.sleep(2)
        report = {
            "passed": True, "capacity_only": True, "product_tested": False,
            "build_executed": False, "private_credentials_loaded": False,
            "samples": samples, "minimum_effective_ram": 8 * 1024 ** 3,
            "minimum_disk": 3 * 1024 ** 3,
            "memory_reserve": original.STOP_RAM, "disk_reserve": original.STOP_DISK,
        }
        if original.STOP_RAM != 750 * 1024 ** 2 or original.STOP_DISK != 750_000_000:
            raise RuntimeError("E_CAPACITY_RESERVE")
        print(json.dumps(report, sort_keys=True))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--expected-sha", required=True)
    arguments = parser.parse_args()
    try:
        capacity(arguments.expected_sha)
    except Exception:
        print("E_PREPARATION_CAPACITY", file=sys.stderr)
        raise SystemExit(1) from None
