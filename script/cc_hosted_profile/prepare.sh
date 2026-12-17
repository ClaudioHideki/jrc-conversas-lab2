#!/usr/bin/env bash
set -euo pipefail
bash -n script/cc_hosted_profile/prepare.sh
python3 -B - <<'PY'
import ast
from pathlib import Path
paths = sorted(Path("script/cc_hosted_profile").glob("*.py"))
assert len(paths) == 7
for path in paths:
    ast.parse(path.read_text(), filename=str(path))
print("public_preparation_syntax_passed=7")
PY
# The unchanged 43 policy cases already passed in the previous exact-source run.
python3 -B -m unittest discover -s script/cc_hosted_profile -p test_transport.py
python3 -B -m unittest discover -s script/cc_hosted_profile -p test_launcher.py
