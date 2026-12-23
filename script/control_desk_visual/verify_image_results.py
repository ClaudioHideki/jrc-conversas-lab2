"""Final read-only verification of one owned image build and its actual smokes."""
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct

from verify_native_evidence import positive_integer, require

PROJECTS = {'desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'}
DIGEST = re.compile(r'^sha256:[0-9a-f]{64}$')


def validate(build, libraries, fonts, audio, files, ui, source, infrastructure):
    require(build['source_sha'] == source and build['infrastructure_sha'] == infrastructure and
            re.fullmatch('[0-9a-f]{40}', infrastructure), 'Product/infrastructure identity mismatch')
    require(build['image_build_started'] is True and build['build_passed'] is True, 'Image did not build successfully')
    require(build['published'] is False and build['registry_digest'] is None, 'Unexpected registry publication')
    require(DIGEST.fullmatch(build['image_config_digest']) and DIGEST.fullmatch(build['local_manifest_digest']), 'Image digests required')
    require(build['initial']['availableMemory'] >= 8 * 1024 ** 3 and build['initial']['diskFree'] >= 3 * 1024 ** 3, 'Build admission resources not met')
    require(build['minimum_memory'] > 750 * 1024 ** 2 and build['minimum_disk'] > 750_000_000, 'Resource reserve reached')
    require(libraries['passed'] is True and libraries['native_libraries'] is True, 'Native image libraries did not pass')
    require(libraries['ruby'] == '3.4.12' and libraries['ruby_patchlevel'] == 148 and libraries['node'] == 'v24.22.3' and libraries['scout'] == '5.7.0', 'Runtime version mismatch')
    require(libraries['private_data'] is libraries['production_services'] is libraries['whatsapp_sessions'] is False, 'Unexpected real service smoke')
    require(fonts['actual_regular_and_bold_DejaVu'] is fonts['actual_PDF_Unicode_extraction'] is True, 'Real PDF/font smoke missing')
    expected_pcm = hashlib.sha256(b'\x00\x00\xe8\x03\x18\xfc\x00\x00' * 2000).hexdigest()
    require(audio['source_sha'] == source and audio['actual_image_media_dependency_test'] is True and audio['external_PABX_homologation'] is False, 'Audio smoke source mismatch')
    require(audio['decoded'] == {'format': 'wav', 'samples': 8000, 'sample_rate': 8000, 'channels': 1, 'decoded_pcm_sha256': expected_pcm}, 'Actual decoded PCM mismatch')
    require(set(audio['tools']) == {'ffmpeg', 'ffprobe'} and all(value.startswith(name + ' version ') for name, value in audio['tools'].items()), 'Actual media tools missing')
    require(files['source_sha'] == source and positive_integer(files['runtime_files_verified']) and positive_integer(files['native_migrations']), 'Runtime file/migration proof missing')
    require(re.fullmatch('[0-9a-f]{64}', files['manifest_sha256']) and files['compiled_entrypoints'] == 3, 'Compiled CSS/entrypoint proof missing')
    require(ui['passed'] is True and ui['source_sha'] == source and ui['built_image_id'] == build['image_config_digest'], 'Full application UI did not pass for this image')
    require(ui['real_built_application'] is ui['native_login'] is ui['synthetic_database_only'] is True and
            ui['fixture_entry_used'] is ui['external_integration_homologation'] is False, 'Unacceptable application UI proof boundary')
    require(re.fullmatch('[1-9][0-9]*', ui['account_id']), 'Native UI account identity required')
    require(ui['native_login_requests'] == 8, 'Exactly8 actual native sign-ins without retries required')
    expected = {(project, kind) for project in PROJECTS for kind in ('operator', 'denied')}
    actual = [(case['mode'], case['kind']) for case in ui['cases']]
    require(len(actual) == len(set(actual)) == 8 and set(actual) == expected, 'Full UI identity matrix incomplete or duplicated')
    require(len({case['authenticated_native_user_id'] for case in ui['cases']}) == 8, 'Independent synthetic native sessions required')
    for case in ui['cases']:
        require(case['native_login_status'] == 200, 'Native login failed or was throttled')
        require(case['errors'] == case['serverErrors'] == case['failedAssets'] == [], 'UI errors or missing real assets')
        require(positive_integer(case['authenticated_native_user_id']), 'Authenticated user identity missing')
        require(case['native_room_subscription'] == {'channel': 'RoomChannel', 'account_id': ui['account_id'],
                                                     'user_id': str(case['authenticated_native_user_id'])}, 'Native ActionCable subscription identity mismatch')
        if case['kind'] == 'operator':
            require(case['native_login_and_menu'] is case['reload_preserved'] is True and case['native_cards'] == 15, 'Native menu/cards/persistence proof missing')
            require(case['actual_dark_theme'] is case['mode'].endswith('dark'), 'Actual theme mismatch')
            ratio = case['contrast']['ratio']
            require(isinstance(ratio, (int, float)) and math.isfinite(ratio) and ratio >= 4.5, 'Full app card contrast insufficient')
            require(case['authenticated_context_status'] == 200, 'Explicit native operator access missing')
            unit = case['unit_editor']
            require(re.fullmatch('[1-9][0-9]*', unit['id']) and unit['created_status'] == 201 and
                    unit['updated_status'] == unit['authenticated_readback_status'] == 200 and
                    unit['persisted_after_reload'] is unit['actual_native_dialog'] is True, 'Real native unit write/readback missing')
        else:
            require(case['native_menu_hidden'] is case['direct_route_not_rendered'] is True and case['authenticated_context_status'] == 401, 'Authenticated negative access proof missing')
    return {'source_sha': source, 'image_config_digest': build['image_config_digest'],
            'local_manifest_digest': build['local_manifest_digest'], 'registry_digest': None,
            'published': False, 'image_is_available_only_on_the_disposable_runner': True,
            'native_libraries_PDF_fonts_XLSX_OCR_Rails_Sidekiq_audio_and_UI_passed': True,
            'full_app_Chrome_cases': 8, 'separate_native_Chrome_cases': 32,
            'not_external_provider_or_production_homologation': True}


def main():
    require(os.name == 'posix' and os.environ['GITHUB_ACTIONS'] == 'true' and os.environ['RUNNER_ENVIRONMENT'] == 'github-hosted', 'Exclusive hosted Linux evidence required')
    source = os.environ['SOURCE_SHA']
    infrastructure = os.environ['EXPECTED_INFRA_SHA']
    require(infrastructure == os.environ['GITHUB_SHA'] and re.fullmatch('[0-9a-f]{40}', infrastructure), 'Exact infrastructure SHA required')
    require(source == '31b52c7fa4cbea7c859d1ebb2b9f68743f3adc83', 'Exact approved product SHA required')
    root = Path(os.environ['RUNNER_TEMP']) / ('jrc-cc-image-' + os.environ['GITHUB_RUN_ID'] + '-1')

    def read(name):
        path = root / name
        require(0 < path.stat().st_size <= 8 * 1024 ** 2, 'Bounded actual report required: ' + name)
        return json.loads(path.read_text().splitlines()[-1])

    # result.json is indented; single-line Ruby output is read separately.
    build = json.loads((root / 'result.json').read_text())
    ui = json.loads((root / 'full-ui/receipt.json').read_text())
    result = validate(build, read('runtime-libraries.json'), read('runtime-fonts.json'), read('runtime-audio.json'), read('runtime-source-assets.json'), ui, source, infrastructure)
    proof_path = Path(os.environ['JRC_CC_NATIVE_PROOF'])
    proof_bytes = proof_path.read_bytes()
    require(hashlib.sha256(proof_bytes).hexdigest() == os.environ['JRC_CC_NATIVE_PROOF_SHA256'], 'Native admission proof changed')
    proof = json.loads(proof_bytes)
    require(proof['source_sha'] == source and proof['native_and_browser_evidence_verified'] is proof['native_run_completed_successfully'] is True, 'Native source admission missing')
    require(proof['preview_only'] is True and proof['privacy_cases']==16 and proof['browser_cases']==32, 'Incomplete visual checks')
    require(proof['native_run']==51325651126 and proof['browser_run']==51325690287 and proof['schema_run']==50151648100, 'Wrong preview runs')
    require(proof['artifact_sha256']==build['native_artifact_sha256']=='51c39af881567841d30cb1a8c77dbbb0fd173bacc4f5499f2834205ae273510f' and proof['browser_sha256']=='67934da3b13b26d4b7c137d67d358f8725c2b6bcdb5e3e7159a565c22bce2f07' and
            proof['schema_sha256']=='e600c71ecd6cdaa633bb2c1d97fa1b4e25cb573382b7977cefd31b6c03f85d30', 'Preview receipt digest mismatch')
    require(len(proof['all_gates'])==13 and len(proof['tests'])==7 and all(positive_integer(n) for n in proof['tests'].values()), 'Missing current gates')
    require(proof['original_passes']==0 and proof['blocked_originals']==5 and proof['independent_public_passes']==5, 'Original results misreported')
    require(proof['prior_run']==50163904530 and proof['retest_run']==50174007843, 'Regression evidence changed')
    result.update(original_passes=0,blocked_originals=5,independent_public_passes=5,prior_run=proof['prior_run'],retest_run=proof['retest_run'])
    result.update(browser_run=proof['browser_run'],schema_run=proof['schema_run'],verified_tests=proof['tests'])
    manifest = json.loads((root / 'candidate-source-files.json').read_text())
    require(read('runtime-source-assets.json')['runtime_files_verified'] == len(manifest), 'Runtime source inventory mismatch')
    session_path = Path(os.environ['RUNNER_TEMP']) / ('cc-image-session-' + os.environ['GITHUB_RUN_ID'] + '.private')
    session = json.loads(session_path.read_text())
    require(session['source_sha'] == source and session['external_provider_connected'] is False and str(session['account_id']) == ui['account_id'], 'Wrong private synthetic session')
    for case in ui['cases']:
        actor = session['targets'][case['mode']][case['kind']]
        require(actor['user_id'] == case['authenticated_native_user_id'], 'UI session actor mismatch')
        screenshot = case['screenshot']
        expected_name = case['mode'] + '-' + case['kind'] + '.png'
        require(screenshot['basename'] == expected_name, 'Screenshot origin mismatch')
        raw = (root / 'full-ui' / expected_name).read_bytes()
        require(raw.startswith(b'\x89PNG\r\n\x1a\n') and hashlib.sha256(raw).hexdigest() == screenshot['sha256'], 'Screenshot integrity mismatch')
        width, height = struct.unpack('>II', raw[16:24])
        require(width == (390 if case['mode'].startswith('mobile') else 1440) and height > 0, 'Actual viewport screenshot required')
    require(ui["module_view"]==dict(account=1,modules=19,categories=4,readonly=True), "Missing read-only agent matrix")
    require(proof["matrix_tests"]>=10 and proof["upgraded_schema"]=="c183a588ad9a33cace3b75c5e0e1b7595d9c3a24a2630db5cd60f4213cdd6a34","Missing Rails matrix and schema proof")
    result.update(matrix_tests=proof["matrix_tests"],upgraded_schema=proof["upgraded_schema"])
    require(proof["additional_layout_cases"]==36 and proof["restricted_browser_cases"]==16,"Additional integrated layout cases missing")
    require(set(ui["desk_screens"])=={"desk-"+mode+".png" for mode in ("desktop-light","desktop-dark","mobile-light","mobile-dark")},"Missing dashboard screenshots")
    for name,sha in ui["desk_screens"].items():
        raw=(root/"full-ui"/name).read_bytes()
        require(raw.startswith(b"\x89PNG\r\n\x1a\n") and hashlib.sha256(raw).hexdigest()==sha,"Layout screenshot hash mismatch")
    keys="numbers extensions queues ivr hours audio pauses closures distribution permissions recordings pabx approvals general integrations audit".split()
    require(set(ui["section_screens"])=={"section-"+k+".png" for k in keys},"Missing section")
    for filename,h in ui["section_screens"].items():
        require(hashlib.sha256((root/"full-ui"/filename).read_bytes()).hexdigest()==h,"Section integrity")
    require(proof["brd_contracts"]==33 and proof["brd_rails"]>=7, "Missing isolated bRd tests")
    voice=ui['brd']
    require(voice["role"]=="administrator" and voice['local_only'] is True and voice['provider_applied'] is False and
            voice['dispatch']=='inventory_required' and voice['outcome']=='queue_destination',"Expected only a local voice queue rehearsal")
    brd_png=(root/'full-ui'/'flow-brd.png').read_bytes()
    require(brd_png.startswith(b'\x89PNG\r\n\x1a\n') and hashlib.sha256(brd_png).hexdigest()==voice['sha256'],"Missing rehearsal capture")
    result.update(brd_rehearsal=True,brd_contracts=33,brd_rails=proof['brd_rails'])
    result.update(recording_requests=proof["recording_requests"],restricted_browser_cases=16,additional_layout_cases=proof["additional_layout_cases"],desk_sections=len(keys),approval_entry=ui["native_approval_entry"])
    require(len(ui['catalog'])==3, 'Three independent scoped sessions required')
    require(proof['card_tests']>8, 'Catalog UI suite missing')
    seen={row['authenticated_native_user_id'] for row in ui['cases']}
    for row,role,total in zip(ui['catalog'],('administrator','agent','new_administrator'),(15,8,15)):
        require(row['account']==1 and row['role']==role and row['user']==session['catalog'][role]['user_id'] and row['user'] not in seen,'Wrong account or role')
        seen.add(row['user'])
        require(row['authorized']==(0 if role=='new_administrator' else 8) and row['cards']==total and row['restricted']==0, 'Card counts changed')
        require(row['direct_section_denied']==(role=='agent') and row['protected_data_denied'] is True and row['authenticated_denial'] in (401,403), 'Missing restricted section denial')
        require(len(set(row['opened']))==dict(administrator=7,agent=0,new_administrator=15)[role], 'Unverified navigation')
        png=(root/'full-ui'/('catalog-'+role+'.png')).read_bytes()
        require(hashlib.sha256(png).hexdigest()==row['screenshot_sha256'], 'Wrong catalog screenshot')
    result.update(administrator_cards=15,administrator_links=15,new_admin_links=15,agent_cards=8,card_tests=proof['card_tests'])
    result.update(infrastructure_sha=infrastructure, native_run=proof['native_run'], native_artifact_sha256=proof['artifact_sha256'],
                  initial=build['initial'], minimum_memory=build['minimum_memory'], minimum_disk=build['minimum_disk'], final=build['final'])
    hashes = {}
    for path in sorted(root.rglob('*')):
        if path.is_file():
            digest = hashlib.sha256()
            with path.open('rb') as stream:
                for chunk in iter(lambda: stream.read(256 * 1024), b''):
                    digest.update(chunk)
            hashes[path.relative_to(root).as_posix()] = digest.hexdigest()
    result['evidence_sha256'] = hashes
    with (root / 'candidate-summary.json').open('x') as stream:
        json.dump(result, stream, indent=2)
    print(json.dumps(result))


if __name__ == '__main__':
    main()
