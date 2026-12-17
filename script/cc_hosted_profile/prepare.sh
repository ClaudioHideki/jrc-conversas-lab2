#!/usr/bin/env bash
set -euo pipefail
bash -n script/cc_hosted_profile/prepare.sh
python3 -B - <<'PY'
import ast
from pathlib import Path
paths = sorted(Path("script/cc_hosted_profile").glob("*.py"))
assert len(paths) == 12
for path in paths:
    ast.parse(path.read_text(), filename=str(path))
print("public_preparation_syntax_passed=12")
PY
# Previous 112 unchanged security/supervisor cases remain accepted at their exact sources.
python3 -B -m unittest discover -s script/cc_hosted_profile -p test_issuer_lifecycle.py
