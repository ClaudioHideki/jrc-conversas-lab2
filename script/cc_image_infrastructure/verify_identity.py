"""Read-only exact product and infrastructure admission; no API or build."""
import json
import os
from pathlib import Path
import subprocess

BASE_SOURCE = '730a4f6b56c7e0d9a51597da5a87afaf4e0a2776'
PRODUCT = '3c25e85dbfcf5f9647621e4d3efae7dc0ec8ecf6'
BRANCH = 'codex/control-desk-image-ci-20261204'
ALLOWED = [".github/workflows/teste-runner.yml","script/cc_image_infrastructure/guarded_image_build.mjs","script/cc_image_infrastructure/guarded_image_build.test.mjs","script/cc_image_infrastructure/image_navigation.mjs","script/cc_image_infrastructure/image_smoke.sh","script/cc_image_infrastructure/image_ui_probe.mjs","script/cc_image_infrastructure/verify_identity.py","script/cc_image_infrastructure/verify_image_results.py","script/cc_image_infrastructure/verify_image_results_test.py"]


def git(root, *args):
    return subprocess.check_output(['git', *args], cwd=root, text=True).strip()


def main():
    assert os.environ['GITHUB_ACTIONS'] == 'true' and os.environ['RUNNER_ENVIRONMENT'] == 'github-hosted'
    assert os.environ['GITHUB_REPOSITORY'] == 'ClaudioHideki/jrc-conversas-lab2'
    assert os.environ['GITHUB_REPOSITORY_ID'] == '1402004925'
    assert os.environ['GITHUB_REF_NAME'] == BRANCH and os.environ['GITHUB_EVENT_NAME'] == 'workflow_dispatch'
    assert os.environ['GITHUB_RUN_ATTEMPT'] == '1'
    infrastructure = Path(os.environ['JRC_CC_INFRASTRUCTURE_WORKSPACE']).resolve(strict=True)
    product = Path(os.environ['JRC_CC_PRODUCT_WORKSPACE']).resolve(strict=True)
    workspace = Path(os.environ['GITHUB_WORKSPACE']).resolve(strict=True)
    assert infrastructure == workspace / 'infrastructure' and product == workspace / 'product'
    assert git(infrastructure, 'rev-parse', 'HEAD') == os.environ['EXPECTED_INFRA_SHA'] == os.environ['GITHUB_SHA']
    subprocess.run(['git', 'merge-base', '--is-ancestor', BASE_SOURCE, 'HEAD'], cwd=infrastructure, check=True)
    assert git(product, 'rev-parse', 'HEAD') == os.environ['SOURCE_SHA'] == PRODUCT
    assert git(infrastructure, 'status', '--porcelain') == git(product, 'status', '--porcelain') == ''
    assert git(infrastructure, 'diff', '--name-only', BASE_SOURCE, 'HEAD').splitlines() == ALLOWED
    print(json.dumps({'product_sha': PRODUCT, 'infrastructure_base_sha': BASE_SOURCE, 'infrastructure_sha': os.environ['GITHUB_SHA'],
                      'changed_paths': ALLOWED, 'no_product_source_changes': True, 'image_build_started': False}))


if __name__ == '__main__':
    main()
