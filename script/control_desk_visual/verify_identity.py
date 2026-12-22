"""Read-only exact product and infrastructure admission; no API or build."""
import json
import os
from pathlib import Path
import subprocess

BASE_SOURCE = '0257655e7706ca9aaf65130adbf8e702c1038964'
PRODUCT = '023fdafd65b589dc370a577404c5f55f563eb35e'
BRANCH = 'codex/control-desk-visual-image-ci-20261217'
ALLOWED = [".github/workflows/teste-runner.yml","script/control_desk_visual/archive_image.py","script/control_desk_visual/guarded_image_build.mjs","script/control_desk_visual/guarded_image_build.test.mjs","script/control_desk_visual/image_navigation.mjs","script/control_desk_visual/image_smoke.sh","script/control_desk_visual/image_ui_probe.mjs","script/control_desk_visual/upload_private.py","script/control_desk_visual/verify_identity.py","script/control_desk_visual/verify_image_results.py","script/control_desk_visual/verify_image_results_test.py","script/control_desk_visual/verify_preview.py"]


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
