"""Synthetic final-verifier unit tests, never evidence of a built image."""
import copy
import hashlib
import unittest

from verify_image_results import validate
from verify_native_evidence import EvidenceError

SOURCE = 'a' * 40


def evidence():
    build = {'source_sha': SOURCE, 'infrastructure_sha': SOURCE, 'image_build_started': True, 'build_passed': True,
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
          'real_built_application': True, 'native_login': True, 'synthetic_database_only': True,
          'fixture_entry_used': False, 'external_integration_homologation': False, 'cases': []}
    for mode in ('desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'):
        for kind in ('operator', 'denied'):
            case = {'mode': mode, 'kind': kind, 'authenticated_native_user_id': len(ui['cases']) + 1,
                    'errors': [], 'serverErrors': [], 'failedAssets': []}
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
        result = validate(*evidence(), SOURCE)
        self.assertEqual((result['full_app_Chrome_cases'], result['separate_native_Chrome_cases']), (8, 308))
        self.assertFalse(result['published'])
        self.assertIsNone(result['registry_digest'])
        self.assertTrue(result['not_external_provider_or_production_homologation'])

    def test_wrong_code_image_or_unapproved_runtime_is_rejected(self):
        for index, field, value in [(0, 'source_sha', 'e' * 40), (0, 'build_passed', False),
                                    (1, 'scout', '5.3.3'), (2, 'actual_regular_and_bold_DejaVu', False),
                                    (4, 'compiled_entrypoints', 2), (5, 'built_image_id', 'sha256:' + 'e' * 64),
                                    (5, 'fixture_entry_used', True), (0, 'published', True)]:
            data = evidence()
            data[index][field] = value
            with self.subTest(index=index, field=field), self.assertRaises(EvidenceError):
                validate(*data, SOURCE)

    def test_resource_floor_and_reserve_cannot_be_reduced(self):
        for section, field, value in [('initial', 'availableMemory', 5 * 1024 ** 3),
                                      ('initial', 'diskFree', 1024 ** 3), (None, 'minimum_memory', 750 * 1024 ** 2),
                                      (None, 'minimum_disk', 750_000_000)]:
            data = evidence()
            target = data[0][section] if section else data[0]
            target[field] = value
            with self.subTest(field=field), self.assertRaises(EvidenceError):
                validate(*data, SOURCE)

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
                validate(*data, SOURCE)

    def test_invented_audio_hash_or_external_source_is_rejected(self):
        data = evidence()
        data[3]['decoded']['decoded_pcm_sha256'] = '0' * 64
        with self.assertRaises(EvidenceError):
            validate(*data, SOURCE)
        data = evidence()
        data[3]['external_PABX_homologation'] = True
        with self.assertRaises(EvidenceError):
            validate(*data, SOURCE)


if __name__ == '__main__':
    unittest.main()
