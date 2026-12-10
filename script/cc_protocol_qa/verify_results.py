"""Strict directed evidence for source-bound segment sentiment; no provider homologation claim."""
from collections import Counter
import json
import re
import os
from pathlib import Path
import sys

PROJECTS = {'desktop-light', 'desktop-dark', 'mobile-light', 'mobile-dark'}
TITLE = 'native human Nico correction preserves immutable source, reviewed conflicts and independent authority'
SPEECH_TITLE = 'native account speech settings preserve explicit review, current identity and no provider generation'
PAUSE_TITLE = 'local pause catalog editor persists HH:MM, pagination, explicit policy and reviewed conflicts'

def read(path):
    return json.loads(Path(path).read_text())

def cases(node):
    for suite in node.get('suites', []):
        yield from cases(suite)
    for spec in node.get('specs', []):
        yield spec

def rails(data, collected):
    summary = data['summary']
    expected = {row['id']: (row['full_description'], row['file_path'], row['line_number']) for row in collected['examples']}
    actual = {row['id']: (row['full_description'], row['file_path'], row['line_number']) for row in data['examples']}
    assert len(expected) == len(collected['examples']) == len(actual) == len(data['examples']) == summary['example_count']
    assert actual == expected and summary['example_count'] > 100
    assert all(summary[key] == 0 for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count'])
    assert all(row['status'] == 'passed' for row in data['examples'])
    counts = Counter(row['file_path'].removeprefix('./') for row in data['examples'])
    required = {'spec/services/jrc_voice_quality/analysis_metric_reader_spec.rb': 22, 'spec/services/jrc_voice_quality/analysis_provenance_spec.rb': 13, 'spec/services/jrc_voice_quality/call_processing_reader_spec.rb': 8, 'spec/services/jrc_voice_quality/openai_client_spec.rb': 18, 'spec/services/jrc_voice_quality/processor_spec.rb': 18, 'spec/services/jrc_voice_quality/segment_sentiment_spec.rb': 16, 'spec/services/jrc_voice_quality/supabase_client_request_spec.rb': 3, 'spec/services/jrc_voice_quality/supabase_client_scope_spec.rb': 13, 'spec/services/jrc_ai/speech_synthesis/configuration_spec.rb': 15, 'spec/services/jrc_ai/speech_synthesis/request_spec.rb': 18, 'spec/services/jrc_contact_center/audio_synthesis_client_spec.rb': 15, 'spec/services/jrc_voice_quality/transcription_timing_spec.rb': 21, 'spec/requests/api/v1/accounts/jrc_contact_center/recording_transcripts_spec.rb': 18, 'spec/requests/api/v1/accounts/jrc_contact_center/quality_reviews_spec.rb': 22, 'spec/services/jrc_contact_center/quality_review_source_spec.rb': 12, 'spec/services/jrc_contact_center/quality_analysis_snapshot_spec.rb': 30, 'spec/services/jrc_contact_center/quality_review_write_spec.rb': 8, 'spec/services/jrc_contact_center/synthetic_recorded_call_quality_spec.rb': 8, 'spec/services/jrc_voice_quality/call_processing_lock_spec.rb': 6, 'spec/services/jrc_contact_center/pause_catalog_spec.rb': 28, 'spec/requests/api/v1/accounts/jrc_contact_center/pause_catalog_spec.rb': 14}
    required.update({'spec/services/jrc_contact_center/nico_recording_source_spec.rb': 15, 'spec/services/jrc_contact_center/nico_recording_processor_spec.rb': 9})
    required.update({'spec/requests/api/v1/accounts/jrc_ai/speech_configurations_spec.rb': 21, 'spec/requests/api/v1/accounts/jrc_ai/speech_configuration_concurrency_spec.rb': 2})
    assert dict(counts) == required and summary['example_count'] == 373
    descriptions = '\n'.join(row['full_description'] for row in data['examples'])
    for required in ['withdraws already fetched segment estimates', 'blocks the segment-bearing source',
                     'preserves real timestamps when optional segment estimates', 'uses one existing request and account provider',
                     'keeps the legacy request', 'rejects a changed call or invalid timeline']:
        assert required in descriptions, required
    return {'examples': len(actual), 'files': dict(counts), 'failures': 0, 'pending': 0, 'outside_errors': 0}

def vue(data):
    expected = {'RecordingTranscript.spec.js': 39, 'RecordingAnalysis.spec.js': 20,
                'RecordingDetailsDialog.spec.js': 28, 'ScopedNativeRecordingPlayer.spec.js': 23, 'PauseCatalogEditor.spec.js': 21}
    expected.update({'ProviderSpeechConfiguration.spec.js': 13, 'JrcAiSettingsPage.spec.js': 10, 'jrcAiSpeechIdentity.spec.js': 4})
    assert data['numTotalTests'] == data['numPassedTests'] == 158
    assert data['numFailedTests'] == data['numPendingTests'] == 0
    assert len(data['testResults']) == 8
    assert {Path(row['name']).name: len(row['assertionResults']) for row in data['testResults']} == expected
    assert all(row['status'] == 'passed' and not row.get('failureMessage') and all(
        case['status'] == 'passed' and not case.get('failureMessages') for case in row['assertionResults']
    ) for row in data['testResults'])
    return {'examples': 158, 'files': expected, 'failures': 0, 'pending': 0}

def chrome(data, collection=False):
    assert not data.get('errors')
    tests = [(spec, test) for spec in cases(data) for test in spec['tests']]
    assert len(tests) == 12
    identities = [(spec['title'],test['projectName']) for spec,test in tests]
    assert len(set(identities)) == 12 and set(identities) == {(title,project) for title in [TITLE,PAUSE_TITLE,SPEECH_TITLE] for project in PROJECTS}
    if collection:
        return {'collected': 12, 'projects': sorted(PROJECTS)}
    assert data['stats']['expected'] == 12 and all(data['stats'][key] == 0 for key in ['unexpected', 'flaky', 'skipped'])
    assert all(test['status'] == 'expected' and len(test['results']) == 1 and test['results'][0]['status'] == 'passed'
               and not test['results'][0].get('errors') and test['results'][0].get('retry', 0) == 0 for _, test in tests)
    folder = Path('.codex/call-center-native-e2e')
    receipts = [read(path) for path in folder.glob('*-timed-transcript.json')]
    assert len(receipts) == 4 and {row['project'] for row in receipts} == PROJECTS
    for row in receipts:
        assert row['sha'] == os.environ['GITHUB_SHA'] and row['synthetic'] is True
        assert row['actual_dark_theme'] == row['project'].endswith('dark')
        assert row['actual_duration_seconds'] == 90
        assert row['actual_seek_seconds'] == row['actual_player_progress_seconds'] == 85
        assert row['segment_sentiments'] == [
            {'segment_id': '0', 'sentiment': 'negativo', 'confidence': 'media'},
            {'segment_id': '1', 'sentiment': 'critico', 'confidence': 'baixa'},
        ]
        source = row['segment_sentiment_source']
        assert source['audio_sha256'] == row['audio_sha256']
        assert source['call_id'] == row['call_id']
        native_controls(row['native_audio_controls'])
        assert source['schema_version'] == 1 and source['origin'] == 'analysis_of_transcript_segments'
        assert source['model'] == 'synthetic-segment-response-model'
        assert row['page_errors'] == row['prohibited_requests'] == []
        assert row['external_Nico_homologated'] is row['whole_figure20_accepted'] is False
        for key in ['source_and_audio_hash_match', 'seek_did_not_start_playback_or_bypass_audit',
                    'graphical_point_and_keyboard_seek_verified', 'original_untimed_source_case_retained',
                    'estimates_explicitly_textual_and_independent_of_quality_and_human_review',
                    'negative_and_critical_visually_distinguished', 'reload_withdrew_old_audio_and_requires_rebinding']:
            assert row[key] is True, key
        assert len(row['screenshots']) == 4
        assert all(Path(path).is_file() for path in row['screenshots'])
        untimed = read(folder / (row['project'] + '-transcript-native.json'))
        assert untimed['first']['temporal_alignment'] == 'not_supplied_by_native_source'
        assert 'segment_sentiments' not in untimed['first']
        assert untimed['original_preserved_after_human_review'] and untimed['external_Nico_homologation'] is False
        assert all(item['status'] == 404 for item in untimed['denied'])
    pauses=[read(path) for path in folder.glob('*-pause-catalog-literal-completion.json')]
    assert len(pauses)==4 and {row['project'] for row in pauses}==PROJECTS
    for row in pauses:
        assert row['sha']==os.environ['GITHUB_SHA'] and row['synthetic'] is True
        assert row['actual_dark_theme']==row['project'].endswith('dark')
        assert row['canceledWrites']==[] and row['initial_revision']==row['after_cancel_revision']
        role=row['selected_existing_authorized_profile_id']
        assert isinstance(role,str) and role.isdigit() and int(role)>0
        assert row['creation']==row['afterCancel'] and row['creation']['custom_role_ids']==[int(role)]
        assert row['creation']['remunerated'] is True and Path(row['screenshot']).is_file()
        assert all(row[key] is True for key in ['same_existing_case_and_all_original_assertions_retained',
            'profile_persisted_reopened_and_cancelled_change_preserved','real_native_persistence_and_reopen',
            'explicit_remuneration_saved_and_cancellation_preserved','legacy_reasons_without_remuneration_preserved',
            'mandatory_withdrawal_checked_and_disabled','active_call_and_ACW_transition_explained'])
        assert row['external_PABX_or_legal_policy_homologation'] is False
    speech=[read(path) for path in folder.glob('*-speech-provider.json')]
    assert len(speech)==4 and {row['project'] for row in speech}==PROJECTS
    for row in speech:speech_configuration(row,os.environ['GITHUB_SHA'])
    return {'Chrome': 12, 'projects': sorted(PROJECTS), 'external_homologation': False}



def speech_configuration(row, source):
    assert row['product_sha']==source and row['synthetic'] is True
    assert row['project'] in PROJECTS and row['actual_dark_theme']==row['project'].endswith('dark')
    for key in ['account_id','provider_id']:
        assert isinstance(row[key],str) and re.fullmatch(r'[1-9][0-9]*',row[key])
    for key in ['current_account_and_native_administrator','explicit_model_and_review','persisted_and_reloaded',
                'concurrent_revision_refused','conflict_preserved_selection','reload_requires_new_review',
                'chat_settings_and_default_preserved','no_credential_configured','native_restricted_profile_route_denied']:
        assert row[key] is True,key
    assert row['restricted_administrator_denied_status']==401
    assert row['agent_denied_status']==401 and row['native_patch_statuses']==[200,409,200]
    assert row['page_errors']==row['prohibited_requests']==[]
    assert row['actual_provider_generation_executed'] is row['external_homologation'] is row['whole_synthesis_wizard_or_figure_accepted'] is False
    assert len(row['screenshots'])==len(set(row['screenshots']))==4
    assert all(Path(path).is_file() for path in row['screenshots'])
    return True


def native_controls(row):
    assert row['skip_seconds']==15 and row['skipped_positions']==[15,0,0,90]
    assert row['skip_preserved_paused_state'] is True
    assert row['native_audit_status']==200 and row['native_audit_logged'] is True
    assert isinstance(row['native_audit_request_id'],str) and re.fullmatch(r'[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}',row['native_audit_request_id'])
    assert row['playback_rate']==1.5 and abs(row['volume']-0.4)<0.0001
    assert 0.05<row['played_seconds']<90 and row['paused_after_click'] is True
    return True


def nico_sessions(rows, product):
    assert len(rows)==3
    observations=[]
    for row in rows:
        assert row['synthetic'] is True and row['external_provider_execution'] is False
        assert row['source_sha']==product
        assert row['database']=='jrc_sd_bc_portal_concurrency_20261025_test'
        assert len(row['observed_native_sessions'])==1
        sample=row['observed_native_sessions'][0]
        for key in ['owner_backend_pid','contender_backend_pid']:
            assert isinstance(sample[key],int) and not isinstance(sample[key],bool) and sample[key]>0
        assert sample['owner_backend_pid']!=sample['contender_backend_pid']
        observations.append(sample)
    duplicates=[x for x in observations if x.get('rejected_duplicates')==2]
    independent=[x for x in observations if x.get('completed') is True]
    assert len(duplicates)==1 and len(independent)==2
    assert {x['independent_scope'] for x in independent}=={'account','call'}
    return {'actual_PostgreSQL_probes':3,'same_call_duplicates_rejected':2,
            'independent_scopes':['account','call'],'provider_homologated':False}


def provider_sessions(rows, product):
    assert len(rows)==2
    actions={}
    for row in rows:
        assert row['source_sha']==product and row['synthetic'] is True
        assert row['external_provider_execution'] is False
        assert row['database']=='jrc_sd_bc_portal_concurrency_20261025_test'
        assert row['action'] not in actions
        actions[row['action']]=row['http_status']
        assert len(row['observed_native_sessions'])==1
        observation=row['observed_native_sessions'][0]
        for key in ['owner_backend_pid','contender_backend_pid']:
            assert type(observation[key]) is int and observation[key]>0
        assert observation['owner_backend_pid']!=observation['contender_backend_pid']
        assert observation['actual_account_mutex_wait'] is True
    assert actions=={'generic':200,'revocation':401}
    return {'actual_PostgreSQL_provider_probes':2,'generic_edit_preserved_reviewed_voice':True,
            'revoked_permission_rejected_after_real_mutex_wait':True,'external_provider_execution':False}

def verify(mode):
    if mode == 'provider_sessions':
        return provider_sessions([read(p) for p in Path('/tmp').glob('call-center-speech-provider-race-*.json')], os.environ['PRODUCT_SHA'])
    if mode == 'nico_lock':
        return nico_sessions([read(p) for p in Path('/tmp').glob('call-center-nico-processing-lock-*.json')], os.environ['PRODUCT_SHA'])
    if mode == 'rails':
        return rails(read('/tmp/call-center-segment-rspec.json'), read('/tmp/call-center-segment-rspec-collection.json'))
    if mode == 'vue':
        return vue(read('/tmp/call-center-template-vitest.json'))
    if mode == 'collection':
        return chrome(read('/tmp/call-center-template-collection.json'), collection=True)
    assert mode == 'chrome'
    return chrome(read('.codex/call-center-native-e2e/results.json'))

if __name__ == '__main__':
    result = verify(sys.argv[1])
    Path('/tmp/call-center-segment-verified-' + sys.argv[1] + '.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
