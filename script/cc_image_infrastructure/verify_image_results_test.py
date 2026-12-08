"""Synthetic final-verifier unit tests, never evidence of a built image."""
import copy
import hashlib
import unittest

from verify_image_results import validate
from verify_native_evidence import EvidenceError

SOURCE = 'a' * 40
INFRASTRUCTURE = 'e' * 40


def evidence():
    build = {'source_sha': SOURCE, 'infrastructure_sha': INFRASTRUCTURE, 'image_build_started': True, 'build_passed': True,
             'published': False, 'registry_digest': None, 'image_config_digest': 'sha256:' + 'b' * 64,
             'local_manifest_digest': 'sha256:' + 'c' * 64,
             'initial': {'availableMemory': 8 * 1024 ** 3, 'diskFree': 3 * 1024 ** 3},
             'minimum_memory': 751 * 1024 ** 2, 'minimum_disk': 751_000_000}
    libraries = {'passed': True, 'native_libraries': True, 'ruby': '3.4.12', 'ruby_patchlevel': 148,
                 'node': 'v24.22.3', 'scout': '5.7.0', 'private_data': False, 'production_services': False, 'whatsapp_sessions': False}
    fonts = {'actual_regular_and_bold_DejaVu': True, 'actual_PDF_Unicode_extraction': True}
    audio = {'source_sha': SOURCE, 'actual_image_media_dependency_test': True, 'external_PABX_homologation': False,
             'decoded': {'format': 'wav', 'samples': 8000, 'sample_rate': 8000, 'channels': 1,
                         'decoded_pcm_sha256': hashlib.sha256(b'\x00\x00\xe8\x03\x18\xfc\x00\x00' * 2000).hexdigest()},
             'tools': {'ffmpeg': 'ffmpeg version SYNTHETIC', 'ffprobe': 'ffprobe version SYNTHETIC'}}
    files = {'source_sha': SOURCE, 'runtime_files_verified': 1, 'native_migrations': 1,
             'manifest_sha256': 'd' * 64, 'compiled_entrypoints': 3}
    ui = {'passed': True, 'source_sha': SOURCE, 'account_id': '11', 'built_image_id': build['image_config_digest'],
          'real_built_application': True, 'native_login': True, 'native_login_requests': 8, 'synthetic_database_only': True,
          'fixture_entry_used': False, 'external_integration_homologation': False, 'cases': []}
    for mode in ('desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'):
        for kind in ('operator', 'denied'):
            case = {'mode': mode, 'kind': kind, 'authenticated_native_user_id': len(ui['cases']) + 1,
                    'errors': [], 'serverErrors': [], 'failedAssets': [], 'native_login_status': 200}
            case['native_room_subscription'] = {'channel': 'RoomChannel', 'account_id': '11',
                                                'user_id': str(case['authenticated_native_user_id'])}
            if kind == 'operator':
                case.update(native_login_and_menu=True, reload_preserved=True, native_cards=15,
                            actual_dark_theme=mode.endswith('dark'), contrast={'ratio': 5}, authenticated_context_status=200)
                case['unit_editor'] = {'id': str(len(ui['cases']) + 100), 'created_status': 201, 'updated_status': 200,
                                       'authenticated_readback_status': 200, 'persisted_after_reload': True, 'actual_native_dialog': True}
            else:
                case.update(native_menu_hidden=True, direct_route_not_rendered=True, authenticated_context_status=401)
            ui['cases'].append(case)
    return [build, libraries, fonts, audio, files, ui]


class ImageResultsPreparationTest(unittest.TestCase):
    def test_complete_synthetic_tool_fixture_cannot_be_reported_as_registry_or_external_homologation(self):
        result = validate(*evidence(), SOURCE, INFRASTRUCTURE)
        self.assertEqual((result['full_app_Chrome_cases'], result['separate_native_Chrome_cases']), (8, 308))
        self.assertFalse(result['published'])
        self.assertIsNone(result['registry_digest'])
        self.assertTrue(result['not_external_provider_or_production_homologation'])

    def test_wrong_code_image_or_unapproved_runtime_is_rejected(self):
        for index, field, value in [(0, 'source_sha', 'e' * 40), (0, 'infrastructure_sha', 'f' * 40), (0, 'build_passed', False),
                                    (1, 'scout', '5.3.3'), (2, 'actual_regular_and_bold_DejaVu', False),
                                    (4, 'compiled_entrypoints', 2), (5, 'built_image_id', 'sha256:' + 'e' * 64),
                                    (5, 'fixture_entry_used', True), (0, 'published', True)]:
            data = evidence()
            data[index][field] = value
            with self.subTest(index=index, field=field), self.assertRaises(EvidenceError):
                validate(*data, SOURCE, INFRASTRUCTURE)

    def test_native_login_failures_throttling_and_retries_are_rejected(self):
        for status in (401, 429, 500):
            data = evidence()
            data[5]['cases'][0]['native_login_status'] = status
            with self.subTest(status=status), self.assertRaises(EvidenceError):
                validate(*data, SOURCE, INFRASTRUCTURE)
        data = evidence()
        data[5]['native_login_requests'] = 9
        with self.assertRaises(EvidenceError):
            validate(*data, SOURCE, INFRASTRUCTURE)

    def test_resource_floor_and_reserve_cannot_be_reduced(self):
        for section, field, value in [('initial', 'availableMemory', 5 * 1024 ** 3),
                                      ('initial', 'diskFree', 1024 ** 3), (None, 'minimum_memory', 750 * 1024 ** 2),
                                      (None, 'minimum_disk', 750_000_000)]:
            data = evidence()
            target = data[0][section] if section else data[0]
            target[field] = value
            with self.subTest(field=field), self.assertRaises(EvidenceError):
                validate(*data, SOURCE, INFRASTRUCTURE)

    def test_incomplete_repeated_anonymous_or_failed_browser_cases_never_pass(self):
        for change in ('missing', 'duplicate', 'no_user', 'same_user', 'contrast', 'missing_asset', 'allowed_denied', 'foreign_room'):
            data = evidence()
            rows = data[5]['cases']
            if change == 'missing':
                rows.pop()
            elif change == 'duplicate':
                rows[1] = copy.deepcopy(rows[0])
            elif change == 'no_user':
                rows[0]['authenticated_native_user_id'] = 0
            elif change == 'same_user':
                rows[1]['authenticated_native_user_id'] = rows[0]['authenticated_native_user_id']
            elif change == 'contrast':
                rows[0]['contrast']['ratio'] = 2
            elif change == 'missing_asset':
                rows[0]['failedAssets'].append('/vite/dashboard.js')
            elif change == 'foreign_room':
                rows[0]['native_room_subscription']['account_id'] = '22'
            else:
                rows[1]['authenticated_context_status'] = 200
            with self.subTest(change=change), self.assertRaises(EvidenceError):
                validate(*data, SOURCE, INFRASTRUCTURE)

    def test_invented_audio_hash_or_external_source_is_rejected(self):
        data = evidence()
        data[3]['decoded']['decoded_pcm_sha256'] = '0' * 64
        with self.assertRaises(EvidenceError):
            validate(*data, SOURCE, INFRASTRUCTURE)
        data = evidence()
        data[3]['external_PABX_homologation'] = True
        with self.assertRaises(EvidenceError):
            validate(*data, SOURCE, INFRASTRUCTURE)


# Tool-only synthetic identity tests; no subprocess, GitHub, database or build.
import contextlib
import io
import os
from pathlib import Path
from unittest.mock import patch

import verify_identity as infrastructure_identity


class SeparateInfrastructureIdentityTest(unittest.TestCase):
    def check_identity(self, changes=None, git_change=None, failed_ancestry=False):
        workspace = Path('C:/SYNTHETIC-hosted-workspace')
        infrastructure = 'e' * 40
        env = {
            'GITHUB_ACTIONS': 'true', 'RUNNER_ENVIRONMENT': 'github-hosted',
            'GITHUB_REPOSITORY': 'ClaudioHideki/jrc-conversas-lab2', 'GITHUB_REPOSITORY_ID': '1402004925',
            'GITHUB_REF_NAME': infrastructure_identity.BRANCH, 'GITHUB_EVENT_NAME': 'workflow_dispatch',
            'GITHUB_RUN_ATTEMPT': '1', 'GITHUB_SHA': infrastructure, 'EXPECTED_INFRA_SHA': infrastructure,
            'SOURCE_SHA': infrastructure_identity.PRODUCT, 'GITHUB_WORKSPACE': str(workspace),
            'JRC_CC_INFRASTRUCTURE_WORKSPACE': str(workspace / 'infrastructure'),
            'JRC_CC_PRODUCT_WORKSPACE': str(workspace / 'product'),
        }
        env.update(changes or {})

        def fake_git(root, *args):
            if git_change and (root.name, args) == git_change[:2]:
                return git_change[2]
            if args == ('rev-parse', 'HEAD'):
                return infrastructure_identity.PRODUCT if root.name == 'product' else infrastructure
            if args == ('status', '--porcelain'):
                return ''
            if args == ('diff', '--name-only', infrastructure_identity.BASE_SOURCE, 'HEAD'):
                return '\n'.join(infrastructure_identity.ALLOWED)
            raise AssertionError('Unexpected read-only command')

        with patch.dict(os.environ, env, clear=True), \
                patch.object(Path, 'resolve', lambda path, strict=False: path), \
                patch.object(infrastructure_identity, 'git', side_effect=fake_git), \
                patch.object(infrastructure_identity.subprocess, 'run') as ancestry, \
                contextlib.redirect_stdout(io.StringIO()):
            if failed_ancestry:
                ancestry.side_effect = RuntimeError('SYNTHETIC missing product ancestry')
            infrastructure_identity.main()
            ancestry.assert_called_once_with(
                ['git', 'merge-base', '--is-ancestor', infrastructure_identity.BASE_SOURCE, 'HEAD'],
                cwd=workspace / 'infrastructure', check=True,
            )

    def test_separate_real_action_identity_and_pinned_product_are_both_required(self):
        self.assertNotEqual(infrastructure_identity.PRODUCT, infrastructure_identity.BASE_SOURCE)
        self.check_identity()

    def test_wrong_context_or_spoofed_product_infrastructure_or_directory_is_rejected(self):
        for key, value in {
            'GITHUB_ACTIONS': 'false', 'RUNNER_ENVIRONMENT': 'self-hosted',
            'GITHUB_REPOSITORY': 'other/repository', 'GITHUB_REPOSITORY_ID': '1',
            'GITHUB_REF_NAME': 'main', 'GITHUB_EVENT_NAME': 'push', 'GITHUB_RUN_ATTEMPT': '2',
            'GITHUB_SHA': 'f' * 40, 'EXPECTED_INFRA_SHA': 'f' * 40, 'SOURCE_SHA': 'f' * 40,
            'JRC_CC_PRODUCT_WORKSPACE': 'C:/SYNTHETIC-other-project',
            'JRC_CC_INFRASTRUCTURE_WORKSPACE': 'C:/SYNTHETIC-other-project',
        }.items():
            with self.subTest(field=key), self.assertRaises(AssertionError):
                self.check_identity({key: value})

    def test_modified_product_extra_paths_dirty_checkouts_or_foreign_ancestry_are_rejected(self):
        expected = '\n'.join(infrastructure_identity.ALLOWED)
        for root, args, value in [
            ('product', ('rev-parse', 'HEAD'), 'f' * 40),
            ('infrastructure', ('rev-parse', 'HEAD'), 'f' * 40),
            ('product', ('status', '--porcelain'), ' M app/real_product.rb'),
            ('infrastructure', ('status', '--porcelain'), ' M script/guard.py'),
            ('infrastructure', ('diff', '--name-only', infrastructure_identity.BASE_SOURCE, 'HEAD'), expected + '\napp/real_product.rb'),
            ('infrastructure', ('diff', '--name-only', infrastructure_identity.BASE_SOURCE, 'HEAD'), expected.split('\n', 1)[1]),
        ]:
            with self.subTest(root=root, args=args), self.assertRaises(AssertionError):
                self.check_identity(git_change=(root, args, value))
        with self.assertRaises(RuntimeError):
            self.check_identity(failed_ancestry=True)


if __name__ == '__main__':
    unittest.main()
