"""Compile literal Python CI blocks without executing them or loading application data."""
import ast
from pathlib import Path
import re
import shlex
import sys

HEADER = re.compile(r"^( +)python3 -B - <<'([A-Z_]+)'$")


def validate_source(text, filename):
    lines = text.splitlines()
    checked = []
    for index, line in enumerate(lines):
        if 'python3' not in line or '<<' not in line:
            continue
        match = HEADER.fullmatch(line)
        if not match:
            raise ValueError(f'{filename}:{index + 1}: unreviewed Python heredoc syntax')
        prefix, tag = match.groups()
        body = []
        for closing in range(index + 1, len(lines)):
            current = lines[closing]
            if current == prefix + tag:
                break
            if current and not current.startswith(prefix):
                raise ValueError(f'{filename}:{closing + 1}: invalid YAML block indentation')
            body.append(current[len(prefix):] if current else '')
        else:
            raise ValueError(f'{filename}:{index + 1}: missing Python heredoc delimiter')
        source = '\n' * (index + 1) + '\n'.join(body) + '\n'
        ast.parse(source, filename=filename)
        checked.append({'line': index + 1, 'end': closing + 1})
    if not checked:
        raise ValueError(f'{filename}: no reviewed Python blocks found')
    return checked


def validate_owned_ticket_step(text):
    """The committed spec refuses any DB except its already prepared own database."""
    blocks = [block for block in text.split('      - name: ')
              if '\n        id: recording_ticket_concurrency\n' in block]
    if len(blocks) != 1:
        raise ValueError('Exactly one native recording Ticket contention gate is required')
    config, command = blocks[0].split('        run: |\n', 1)
    if '\n        env:\n          POSTGRES_DATABASE: corporate_gratuity_disposable\n' not in config:
        raise ValueError('Native recording Ticket contention requires its own disposable PostgreSQL database')
    spec = 'spec/requests/api/v1/accounts/jrc_contact_center/recording_ticket_intake_concurrency_spec.rb'
    if 'bundle exec rspec ' + spec not in command:
        raise ValueError('The actual native recording Ticket contention spec must execute')


COMPLETION_NATIVE = {
    'spec/models/jrc_contact_center/team_queue_link_spec.rb': 3,
    'spec/requests/api/v1/accounts/jrc_contact_center/team_queue_links_spec.rb': 11,
    'spec/requests/api/v1/accounts/jrc_contact_center/recording_action_timelines_spec.rb': 9,
    'spec/requests/api/v1/accounts/jrc_contact_center/recording_action_timeline_tickets_spec.rb': 1,
    'spec/requests/api/v1/accounts/jrc_contact_center/recording_action_timeline_relationship_spec.rb': 3,
    'spec/services/jrc_voice_quality/transcription_timing_spec.rb': 21,
    'spec/services/jrc_voice_quality/openai_client_spec.rb': 18,
    'spec/services/jrc_voice_quality/processor_spec.rb': 18,
    'spec/services/jrc_voice_quality/supabase_client_scope_spec.rb': 13,
    'spec/services/jrc_contact_center/nico_recording_source_spec.rb': 15,
    'spec/services/jrc_contact_center/nico_recording_processor_spec.rb': 9,
    'spec/requests/api/v1/accounts/jrc_ai/speech_configurations_spec.rb': 21,
    'spec/requests/api/v1/accounts/jrc_ai/speech_configuration_concurrency_spec.rb': 2,
    'spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_configuration_spec.rb': 12,
    'spec/services/jrc_ai/speech_synthesis/configuration_spec.rb': 15,
    'spec/services/jrc_ai/speech_synthesis/request_spec.rb': 18,
    'spec/services/jrc_contact_center/audio_synthesis_generation_spec.rb': 18,
    'spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_operations_spec.rb': 17,
    'spec/services/jrc_contact_center/audio_synthesis_request_constraints_spec.rb': 11,
    'spec/services/jrc_contact_center/ivr_draft_write_synthesis_spec.rb': 6,
    'spec/services/jrc_contact_center/audio_synthesis_generation_concurrency_spec.rb': 3,
    'spec/services/jrc_contact_center/audio_synthesis_client_spec.rb': 17,
    'spec/services/jrc_voice_quality/call_processing_lock_spec.rb': 6,
    'spec/services/jrc_voice_quality/segment_sentiment_spec.rb': 16,
    'spec/services/jrc_contact_center/add_contact_center_recording_share_authority_spec.rb': 8,
    'spec/services/jrc_contact_center/module_policy_recordings_share_spec.rb': 6,
    'spec/requests/api/v1/accounts/jrc_contact_center/recording_internal_shares_spec.rb': 12,
}
COMPLETION_VUE = {
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueueLinksPanel.spec.js': 15,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamQueuePolicies.spec.js': 8,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/helpers/teamQueueLinksApi.spec.js': 7,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingActionTimeline.spec.js': 24,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/helpers/recordingActionTimelineApi.spec.js': 10,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/TeamSupervisionEditor.spec.js': 8,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/RecordingInternalShare.spec.js': 13,
    'app/javascript/dashboard/routes/dashboard/jrcContactCenter/helpers/recordingInternalShareApi.spec.js': 16,
}


def workflow_step(text, identity):
    blocks = [block for block in text.split('      - name: ')
              if f'\n        id: {identity}\n' in block]
    if len(blocks) != 1:
        raise ValueError(f'Exactly one {identity} gate is required')
    if '\n        if:' in blocks[0] or '\n        continue-on-error:' in blocks[0]:
        raise ValueError(f'{identity} must not skip or tolerate a failing acceptance gate')
    return blocks[0]


def expected_literal(block):
    """Read the contract literal without executing report checks or imports."""
    lines = block.splitlines()
    dictionaries = []
    for bounds in validate_source(block, 'completion gate'):
        prefix = HEADER.fullmatch(lines[bounds['line'] - 1]).group(1)
        source = '\n'.join(line[len(prefix):] for line in lines[bounds['line']:bounds['end'] - 1])
        tree = ast.parse(source)
        for node in ast.walk(tree):
            if isinstance(node, ast.Assign) and any(isinstance(target, ast.Name) and target.id == 'expected' for target in node.targets):
                dictionaries.append(ast.literal_eval(node.value))
    if len(dictionaries) != 1:
        raise ValueError('Each completion gate requires one literal expected file/count inventory')
    return dictionaries[0]


def require_tokens(block, tokens):
    for token in tokens:
        if token not in block:
            raise ValueError(f'Missing strict completion guard: {token}')


def require_command(block, arguments):
    prefix = ' '.join(arguments[:3])
    commands = [shlex.split(line.strip()) for line in block.splitlines() if line.strip().startswith(prefix + ' ')]
    if commands != [arguments]:
        raise ValueError('Completion gate must execute exactly its reviewed spec inventory without filters')


def validate_completion_gates(text):
    require_tokens(workflow_step(text, 'typed_destination_lint'),
                   ['db/migrate/20261125060000_create_contact_center_typed_destinations.rb'])
    native = workflow_step(text, 'word_completion_native')
    require_tokens(native, ['== 309'])
    if expected_literal(native) != COMPLETION_NATIVE:
        raise ValueError('Native completion file/count inventory changed')
    require_command(native, ['bundle', 'exec', 'rspec', *COMPLETION_NATIVE,
                             '--format', 'progress', '--format', 'json', '--out', '/tmp/call-center-word-completion-rspec.json'])
    require_tokens(native, ["== len(report['examples']) == sum(expected.values()) == 309",
                            "== 0 for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count']",
                            "assert Counter(row['file_path'].removeprefix('./') for row in report['examples']) == expected",
                            "assert len({row['id'] for row in report['examples']}) == 309",
                            "assert all(row['status'] == 'passed' for row in report['examples'])"])

    vue = workflow_step(text, 'word_completion_vue')
    if expected_literal(vue) != {Path(path).name: count for path, count in COMPLETION_VUE.items()}:
        raise ValueError('Vue completion file/count inventory changed')
    require_command(vue, ['pnpm', 'exec', 'vitest', 'run', *COMPLETION_VUE,
                          '--maxWorkers=1', '--minWorkers=1', '--no-file-parallelism', '--reporter=default', '--reporter=json',
                          '--outputFile=/tmp/call-center-word-completion-vitest.json'])
    require_tokens(vue, ["report['numTotalTests'] == report['numPassedTests'] == sum(expected.values()) == 101",
                        "report['numFailedTests'] == report['numPendingTests'] == 0",
                        "len(report['testResults']) == len(expected) == 8",
                        "{Path(row['name']).name: len(row['assertionResults']) for row in report['testResults']} == expected",
                        "len({case['fullName'] for case in suite['assertionResults']}) == len(suite['assertionResults'])",
                        "case['status'] == 'passed' and not case.get('failureMessages')"])

    fresh = workflow_step(text, 'native_schema')
    probe = 'JrcContactCenter::SyntheticTeamQueueSchemaProbe.record("fresh")'
    require_tokens(fresh, ['bundle exec rails db:migrate', probe])
    if fresh.index('bundle exec rails db:migrate') > fresh.index(probe):
        raise ValueError('Fresh team queue probe must follow the real migrations')
    reload = workflow_step(text, 'team_queue_schema_reload')
    require_tokens(reload, ['\n        env:\n          POSTGRES_DATABASE: jrc_cc_access_schema_reload_synthetic\n',
                           'JrcContactCenter::SyntheticTeamQueueSchemaProbe.record("reload")',
                           "assert receipts[0]['structure'] == receipts[1]['structure']",
                           "receipt['product_sha'] == os.environ['GITHUB_SHA']",
                           "receipt['migration_version'] == '20261130150000' and receipt['verified'] is True",
                           "assert receipt['table_count'] == 0", "== len(report['examples']) == sum(expected.values()) == 3"])
    model = 'spec/models/jrc_contact_center/team_queue_link_spec.rb'
    if expected_literal(reload) != {model: 3}:
        raise ValueError('Reload must retain all three actual account/uniqueness constraint cases')
    require_command(reload, ['bundle', 'exec', 'rspec', model, '--format', 'progress', '--format', 'json',
                             '--out', '/tmp/call-center-team-queue-reload-rspec.json'])

    share_probe = 'JrcContactCenter::SyntheticRecordingShareSchemaProbe.record("fresh")'
    require_tokens(fresh, [share_probe])
    if fresh.index('bundle exec rails db:migrate') > fresh.index(share_probe):
        raise ValueError('Fresh recording share probe must follow the real migrations')
    share_reload = workflow_step(text, 'recording_share_schema_reload')
    require_tokens(share_reload, ['\n        env:\n          POSTGRES_DATABASE: jrc_cc_access_schema_reload_synthetic\n',
                                 'JrcContactCenter::SyntheticRecordingShareSchemaProbe.record("reload")',
                                 "assert receipts[0]['structure'] == receipts[1]['structure']",
                                 "receipt['product_sha'] == os.environ['GITHUB_SHA']",
                                 "receipt['migration_version'] == '20261130153000' and receipt['verified'] is True",
                                 "assert receipt['table_count'] == 0",
                                 "len(receipt['structure']['capabilities']) == len(set(receipt['structure']['capabilities'])) == 15",
                                 "len(receipt['structure']['checks']) == 4 and all(row['validated'] for row in receipt['structure']['checks'])"])
    share_spec = 'spec/services/jrc_contact_center/add_contact_center_recording_share_authority_spec.rb'
    if expected_literal(share_reload) != {share_spec: 8}:
        raise ValueError('Reload must retain all eight share migration preservation and rejection cases')
    require_command(share_reload, ['bundle', 'exec', 'rspec', share_spec, '--format', 'progress', '--format', 'json',
                                   '--out', '/tmp/call-center-recording-share-reload-rspec.json'])
    require_tokens(share_reload, ["== len(report['examples']) == sum(expected.values()) == 8",
                                 "== 0 for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count']",
                                 "assert len({row['id'] for row in report['examples']}) == 8",
                                 "assert all(row['status'] == 'passed' for row in report['examples'])"])

    for identity, threshold in [('quality_review_upgrade', '20261126193000'), ('recording_task_upgrade', '20261127003000')]:
        upgrade = workflow_step(text, identity)
        require_tokens(upgrade, [
            'assert values[-1] == 20261202010000 and values.count(20261202010000) == values.count(20261130153000) == values.count(20261130150000) == values.count(20261127003000) == values.count(20261126193000) == 1',
            'assert len(values) == len(set(values))', f'max(value for value in values if value < {threshold})',
            'bundle exec rails db:migrate VERSION="$baseline"',
        ])

    notification_upgrade = workflow_step(text, 'ending_notification_upgrade')
    require_tokens(notification_upgrade, [
        'POSTGRES_DATABASE: jrc_cc_ending_notification_upgrade_synthetic',
        'bundle exec rails db:migrate VERSION=20261130153000',
        "['fresh', 'reload', 'populated']",
        "row['source_sha'] == os.environ['GITHUB_SHA'] and row['synthetic'] is True and row['receipt_count'] == 0",
        "assert all(row['component_hashes'] == stages[0]['component_hashes'] for row in stages)",
        "proof['exact_old_columns_and_values_preserved'] is True",
    ])
    if notification_upgrade.count('          bundle exec rails db:migrate\n') != 2:
        raise ValueError('Notification upgrade requires exactly two complete migrations for idempotence')

    require_tokens(text, ["assert report['numTotalTests'] == report['numPassedTests'] == 141",
                          "'useEndingAutomationEditor.spec.js': 36",
                          "'EndingAutomationEditor.spec.js': 20"])

    require_tokens(text, ["len(pause_alerts) == 4 and {row['project'] for row in pause_alerts} == modes",
                          "len(row['contrast']) == 3 and {item['key'] for item in row['contrast']} == {'configuration-label', 'operator-warning', 'supervisor-warning'}",
                          "assert all(item['ratio'] >= 4.5 for item in row['contrast'])",
                          "row['actual_dark_theme'] == row['actual_operator_dark_theme'] == row['project'].endswith('dark')"])

    require_tokens(text, ["'native-notification-timeline'",
                          "assert len(stages) == len(expected) == len(row['screenshots']) == 24"])

    require_tokens(text, ["flow['native_route_committed_before_reload'] is True and flow['independent_readback_status'] == 200",
                          "flow['native_detail_path'] == f\"/app/accounts/{flow['account_id']}/service-desk/tickets/{ticket['id']}\""])

    require_tokens(text, ["native['summary']['example_count'] == len(native['examples']) == 50",
                          "'spec/services/jrc_contact_center/synthetic_recording_customer_records_seed_spec.rb': 3"])

    require_tokens(text, ["len(manual_tasks) == 4", "row['native_browser_task_list_read_after_creation_status'] == 200",
                          "row['native_browser_refreshed_link_id'] == row['receipt']['link_id'] == row['persisted_link']['id']",
                          "'RecordingManualTasks.spec.js': 21"])

    require_tokens(text, ["len(read_states) == 4", "row['review_count_before'] == row['review_count_after'] and row['writes'] == []",
                          "states['absent']['native_status'] == 422", "states['unavailable']['native_status'] == states['unavailable']['summary_status'] == 503",
                          "row['source_state_restored'] is row['no_queue_or_processing_state_invented'] is True"])
    require_tokens(text, ["'spec/services/jrc_contact_center/recording_processing_state_spec.rb': 6",
                          "'spec/services/jrc_voice_quality/call_processing_reader_spec.rb': 8",
                          "'spec/requests/api/v1/accounts/jrc_contact_center/quality_review_concurrency_spec.rb': 4",
                          "len(row['observations']) == 5 and set(states) == {'absent', 'unavailable', 'processando', 'erro', 'concluido'}",
                          "states['absent']['processing_observation']['actual_api_state'] == 'not_reported'",
                          "processing['actual_api_state'] == processing['native_UI_state'] == mode",
                          "processing['actual_account_id'] == row['account_id'] and processing['actual_recording_id'] == row['recording_id']",
                          "len(row['screenshots']) == 18 and set(row['screenshots']) == expected_states"])

    require_tokens(text, ["native_leads['numPassedTests'] == native_leads['numTotalTests'] == 43",
                          "Path(row['name']).name == 'nativeNavigation.spec.js'",
                          "vue['numTotalTests'] == vue['numPassedTests'] == 72", "'ContextRecordPanels.spec.js': 11",
                          "destination['detail_status'] == destination['reload_status'] == 200 and destination['denied_status'] == 401",
                          "destination['commercial_status_label'] == 'Aberto' and destination['original_status_preserved'] is True",
                          "destination['private_other_owner_and_project_omitted'] is True"])

    require_tokens(text, ["len(role_layouts) == 4", "geometry['native_keyboard_horizontal_scroll_verified'] is True",
                          "row['selected_permissions_after_filtered_save'] == ['jrc_contact_center_configure', 'jrc_contact_center_view', 'jrc_crm']",
                          "row['native_CRM_permission'] == {'before': 401, 'explicitly_selected': True, 'after': 200, 'restored': 401}"])

    timed_fixture = 'spec/services/jrc_contact_center/synthetic_recorded_call_quality_spec.rb'
    quality_counts = expected_literal(workflow_step(text, 'quality_review_preflight'))
    native_context = 'spec/requests/api/v1/accounts/jrc_contact_center/recording_native_context_spec.rb'
    query_spec = 'spec/services/jrc_customers/timeline_query_spec.rb'
    if (quality_counts.get(timed_fixture) != 8 or quality_counts.get(native_context) != 9 or
            quality_counts.get(query_spec) != 4 or sum(quality_counts.values()) != 156):
        raise ValueError('Quality review must retain all147 prior examples plus9 source-bound transcript/provider cases')
    for path, count in [(native_context, 9), (query_spec, 4)]:
        if text.count(f"'{path}': {count}") != 2:
            raise ValueError('Both quality inventories must preserve all scoped audit/query cases')
    if f'bundle exec rspec {query_spec} ' not in workflow_step(text, 'quality_review_preflight'):
        raise ValueError('Native query-source cases must actually run in the preflight')
    if text.count(f"'{timed_fixture}': 8") != 2:
        raise ValueError('Both quality review inventories must require the same eight timed fixture examples')
    require_tokens(text, [
        'synthetic_recorded_call_quality_spec.rb":8',
        "assert len(timed_transcripts) == 4 and {row['project'] for row in timed_transcripts} == expected_projects",
        "flow['actual_duration_seconds'] == 90 and abs(flow['actual_seek_seconds'] - 85) < flow['seek_tolerance_seconds'] == 0.05",
        "flow['disabled_until_exact_audio_bound'] is flow['source_and_audio_hash_match'] is True",
        "flow['seek_did_not_start_playback_or_bypass_audit'] is flow['current_segment_highlighted'] is True",
        "len(set(flow['native_transcript_audit_ids'])) == len(flow['native_transcript_audit_ids']) == 2",
        "flow['external_Nico_homologated'] is flow['whole_figure20_accepted'] is False",
        "flow['graphical_timeline_uses_only_authorized_source_timestamps'] is flow['graphical_point_and_keyboard_seek_verified'] is True",
        "flow['estimates_explicitly_textual_and_independent_of_quality_and_human_review'] is True",
        "flow['negative_and_critical_visually_distinguished'] is True",
        "segment_source['call_id'] == flow['call_id'] and segment_source['audio_sha256'] == flow['audio_sha256']",
        "segment_source['model'] == 'synthetic-segment-response-model'",
        "controls['playback_rate'] == 1.5 and abs(controls['volume'] - 0.4) < 0.0001",
        "0.05 < controls['played_seconds'] < 90 and controls['paused_after_click'] is True",
        "assert len(pause_catalog_completions) == 4 and {row['project'] for row in pause_catalog_completions} == expected_projects",
        "flow['profile_persisted_reopened_and_cancelled_change_preserved'] is True",
        "flow['creation']['custom_role_ids'] == flow['afterCancel']['custom_role_ids'] == [int(flow['selected_existing_authorized_profile_id'])]",
        "flow['creation'] == flow['afterCancel'] and flow['creation']['remunerated'] is True",
    ])

    require_tokens(text, [
        'spec/requests/api/v1/accounts/jrc_contact_center/recording_archives_spec.rb',
        'spec/requests/api/v1/accounts/jrc_contact_center/recording_archive_concurrency_spec.rb',
        "'spec/requests/api/v1/accounts/jrc_contact_center/recording_archives_spec.rb': 22",
        "'spec/requests/api/v1/accounts/jrc_contact_center/recording_archive_concurrency_spec.rb': 3",
        "'/jrcContactCenter/composables/useRecordingArchive.spec.js': 23",
        "assert len(archives) == 4 and {row['project'] for row in archives} == expected_projects",
        "len(flow['selection']) == len(flow['manifest']['items']) == len(flow['native_audit_receipts']) == 2",
        "flow['viewer_without_download_status'] == 401 and flow['mixed_denied_unit_status'] == 404",
        "flow['explicit_review_before_request'] is flow['single_UI_request_and_delivery'] is True",
    ])

    require_tokens(text, ["SyntheticSynthesisSchemaProbe.record(\"fresh\")","SyntheticSynthesisSchemaProbe.record(\"reload\")","assert {row['stage'] for row in synthesis_schema} == {'fresh', 'reload'}","assert all(row['source_sha'] == os.environ['GITHUB_SHA'] and row['schema_verified'] is True for row in synthesis_schema)","assert len({row['schema_token'] for row in synthesis_schema}) == 1","assert len({row['sql_source_SHA256'] for row in synthesis_schema}) == 1","assert all(len(row['stored_tokens']) == 2 and set(row['stored_tokens'].values()) == {row['schema_token']} for row in synthesis_schema)"])
    require_tokens(text, ["assert summaries['call-center-rspec.json']['example_count'] == 4012",
                         "assert vue['numPassedTests'] == vue['numTotalTests'] == 2942",
                          'python3 -B script/jrc_call_center_traceability_test.py',
                          'python3 -B script/jrc_call_center_traceability.py',
                          "template_tests = {'IvrFlowEditor.spec.js': 5, 'ivrTemplates.spec.js': 5}",
                          "assert vue['numFailedTests'] == vue['numPendingTests'] == 0",
                          "assert len(vue['testResults']) == 220 and all(row['status'] == 'passed' for row in vue['testResults'])",
                          'app/javascript/dashboard/helper/specs/routeHelpers.spec.js',
                          'app/javascript/dashboard/helper/specs/permissionsHelper.spec.js',
                          "'/helper/specs/routeHelpers.spec.js': 26",
                          "'/helper/specs/permissionsHelper.spec.js': 9",
                          "'/jrcContactCenter/navigationPermissions.spec.js': 10",
                          "assert len(selected) == 1 and len(selected[0]['assertionResults']) == count"])
    require_tokens(text, ["'ReportsPage.spec.js': 15",
                          "assert len(reports_vue) == 1 and len(reports_vue[0]['assertionResults']) == 15",
                          "assert len(native_reports) == 4 and {row['project'] for row in native_reports} == expected_projects",
                          "row['native_SQL_and_authenticated_HTTP'] is row['foreign_account_fact_excluded'] is True",
                          "row['metrics']['tma_seconds'] == '62.5'",
                          "row['native_decimal_string_rendered_as_duration'] is True",
                          "row['denied_without_reports_status'] == 401 and row['observed_contrast']['ratio'] >= 4.5"])
    require_tokens(text, ["expected.update({'useRecordingArchive.spec.js': 23})", "len(report['testResults']) == 35"])
    if text.index('      - name: Focused native recordings selection') > text.index('      - name: Incremental Ruby lint'):
        raise ValueError('Run scoped recording Vue checks before the broad Ruby gate')
    require_tokens(text, ["provenance['source_id'] == original_revision['original']['id']",
                          "provenance['source_state'] == original_revision['original'].get('status')",
                          "provenance['source_sha256'] == original_revision['source_sha256']",
                          "provenance['native_GET_and_read_only_UI_match'] is provenance['human_revision_not_used_as_original_version'] is True"])
    require_tokens(text, ["confidence['value'] == 'baixa' and confidence['sentiment_confidence'] is None",
                          "confidence['source_reported_low_confidence_visible'] is confidence['no_inferred_threshold_or_action'] is True",
                          "confidence['contrast']['ratio'] >= 4.5",
                          "'RecordingAnalysis.spec.js': 20", "report['numTotalTests'] == report['numPassedTests'] == 581"])
    require_tokens(text, ["0 <= popup['left'] < popup['right'] <= popup['viewport_width'] and popup['horizontal_overflow'] is False",
                          "960 <= popup['width'] <= 1024 and popup['tab_rows'] == 1",
                          "popup['viewport_width'] == 390 and popup['width'] <= 390"])
    require_tokens(text, ["reviewed_list['actual_GET_status'] == 200 and reviewed_list['recording_id'] == row['recording_id']",
                          "reviewed_list['human_review'] == {'revision': row['native']['actual_native_revisions'][-1]['revision']} == {'revision': 3}",
                          "reviewed_list['original_sentiment'] == 'positivo' and reviewed_list['original_score'] == 0",
                          "reviewed_list['actual_UI_after_reload'] is reviewed_list['native_listener_without_review_permission'] is True",
                          "reviewed_list['contrast']['ratio'] >= 4.5",
                          "len(stages) == len(expected) == len(row['screenshots']) == 24",
                          "'existing-native-ending-context-reloaded', 'native-list-human-review']",
                          'recording_quality_reports_spec.rb":25'])
    require_tokens(text, ["native_attendant['actual_native_recording_GET_status'] == 200 and native_attendant['recording_id'] == row['recording_id']",
                          "native_attendant['id'] and native_attendant['name']",
                          "native_attendant['details_UI_matches_native_DTO'] is native_attendant['review_UI_matches_native_DTO'] is True"])
    require_tokens(text, ["flow['actual_UI_denied_unit_status'] == 404 and flow['actual_UI_filter_names_withdrawn_after_server_denial'] is True"])
    require_tokens(text, ["flow['actual_UI_explicit_clear_recovery_status'] == 200 and flow['actual_UI_filter_names_reloaded_after_explicit_clear'] is True"])
    require_tokens(text, ["assert stats['expected'] == 312", "'AcwRuleTarget.spec.js': 12", "'useScopedRecordings.spec.js': 64",
                          "'spec/requests/api/v1/accounts/jrc_contact_center/recording_filter_shapes_spec.rb': 28",
                          "'spec/requests/api/v1/accounts/jrc_contact_center/recording_people_filters_spec.rb': 8",
                          '"spec/requests/api/v1/accounts/jrc_contact_center/recording_quality_report_concurrency_spec.rb":4',
                          "flow['native_lookup_ids'] == [flow['last_attendant_id']]",
                          "flow['previous_attendant_status'] == 200 and flow['previous_attendant_total'] == 0",
                          "flow['team_semantics'] == 'current_queue_links_not_historical_team'",
                          "flow['team_requires_native_authority_status'] == flow['foreign_account_status'] == 401",
                          "sorted(ids) == sorted(csv['ids']) and csv['actual_UI_download'] is True",
                          "hashlib.sha256(Path(csv['file']).read_bytes()).hexdigest() == csv['sha256']"])
    require_tokens(text, ["'spec/requests/api/v1/accounts/jrc_contact_center/recording_protocol_automation_spec.rb': 1",
                          '"spec/requests/api/v1/accounts/jrc_contact_center/recording_ticket_filter_concurrency_spec.rb":1',
                          "Path('/tmp/call-center-recording-protocol-preflight.json').read_text()",
                          "len(protocol_filters) == 4",
                          "flow['native_protocol_semantics'] == 'linked_Service_Desk_Ticket_number'",
                          "flow['native_filtered_ids'] == [flow['recording_id']] and flow['native_quality_universe'] == 1",
                          "flow['independent_Service_Desk_denial_status'] == 401 and flow['reports_permission_not_granted'] is True",
                      "flow['actual_UI_denial_status'] == 401 and flow['explicit_denied_filter_recovery_total'] == 21"])
    require_tokens(text, ["flow['current_Cadastro_Mestre_company_id'].isdigit() and flow['actual_native_company_picker_used'] is True",
                          "flow['company_filter_persisted_after_reload_and_explicitly_cleared'] is True",
                          "flow['independent_Cadastro_Mestre_denial_status'] == 401"])
    require_tokens(text, ["len(csv['native_export_audit_ids']) == len(set(csv['native_export_audit_ids'])) == 2",
                          "set(csv['native_export_audit_ids']).isdisjoint(csv['previous_native_export_audit_ids'])",
                          "csv['previous_native_export_audits_preserved_unchanged'] is True",
                          "csv['audit_scope'] == 'exact_new_events_since_owned_scenario_baseline'"])
    require_tokens(text, ["permissions = geometry['native_permission_rows']",
                          "grant['input_values'] == grant['operation_values'] == [grant['permission']]",
                          "grant['visible_label'] == grant['accessible_label'] and grant['visible_label'].strip()",
                          "len(team_layouts) == 4",
                          "960 <= geometry['width'] <= 1024 and geometry['tab_rows'] == 1",
                          "row['explicit_cancel_preserved_native_team'] is row['no_automatic_participation_granted'] is True"])
    require_tokens(text, ["len(team_queue_navigation) == 4",
                          "row['route_query']['queues_tab'] == 'queues' and row['route_query']['queues_q'] == row['queue_name']",
                          "row['route_query']['queues_page'] == '1' and 'queues_status' not in row['route_query']",
                          "row['route_query']['teams_q'] == row['team_return_context_preserved'] and row['team_return_context_preserved']",
                          "row['native_list_GET_status'] == 200 and row['native_queue_editor_opened'] is True",
                          "row['unscoped_team_link_rejected_status'] == 422 and row['unscoped_team_link_reason'] == 'ineligible_team_queue'",
                          "coverage['scope'] == 'BUSINESS_UNIT' and str(coverage['team_id']) == row['team_id']",
                          "row['queue_membership_count_before'] == row['queue_membership_count_after']",
                          "row['horizontal_overflow'] is row['external_PABX_homologated'] is False"])
    require_tokens(text, ["layout = row['actionPlanLayout']",
                          "layout['plan_before_history'] is layout['plan_above_history'] is True and layout['native_task_count'] == 1"])
    require_tokens(text, ["len(flow['configuration_screenshots']) == 4 and set(flow['configuration_screenshots']) == expected_configuration_images",
                          "'ending-notification-configuration'",
                          "for path in expected_configuration_images"])
    require_tokens(text, ["len(native_leads['testResults']) == len(native_lead_files) == 6 and native_lead_files == expected_native_lead_files",
                          "'LeadCreateAuthority.spec.js': 7",
                          "'LeadNativeActions.spec.js': 11"])
    require_tokens(text, ["len({row['account_id'] for row in audit_references}) == 4",
                          "flow['isolated_mode_account'] is True and flow['actual_foreign_account_id'] != flow['account_id']",
                          "flow['actual_foreign_account_status'] == 401"])
    require_tokens(text, ["source_matrix_path = Path('docs/jrc_contact_center/stages_0_2_review_20261116.json')",
                          "matrix = json.loads(source_matrix_path.read_text())",
                          "'source_matrix_sha256': hashlib.sha256(source_matrix_path.read_bytes()).hexdigest()"])
    require_tokens(text, ["len(relationship_flows) == 4",
                          "correlation['reported_request_id'] == correlation['submitted_request_id']",
                          "row['native_after']['activity_count'] == 1 and row['errors'] == row['prohibited'] == []"])
    require_tokens(text, ["header = row['header_contrast']",
                          "header['foreground'] == [255, 255, 255, 255] and 'linear-gradient' in header['background_image']",
                          "stop['valid_color'] is True and stop['source'] and stop['color'][3] == 255 and stop['ratio'] >= 4.5"])
    require_tokens(text, ["direction = row['native_direction']",
                          "direction['language'] == 'pt-BR' and direction['explicit_direction'] == 'ltr' and len(direction['selects']) >= 3",
                          "select['background_x'] != '0%' and select['background_y'] == '50%'"])
    require_tokens(text, ["['period', 'page2', 'negative', 'details', 'readonly', 'native-recordings-return']",
                          "assert len(row['screenshots']) == 6 and set(row['screenshots']) == expected"])
    require_tokens(text, ["attendant = flow['native_row_attendant']",
                          "attendant['id'] == flow['last_attendant_id'] and attendant['name'] and attendant['initial_rows'] == 20",
                          "attendant['quality_page'] == 1 and attendant['quality_rows'] == 20",
                          "len(attendant['quality_row_ids']) == len(set(attendant['quality_row_ids'])) == 20",
                          "set(attendant['quality_row_ids']) < set(flow['native_filtered_ids'])",
                          "attendant['actual_UI_matches_lookup_after_reload_and_quality'] is True"])
    require_tokens(text, ["grant['accessible_label_position'] == 'absolute' and grant['accessible_label_parent_position'] == 'relative'",
                          "grant['accessible_label_local_containing_block'] is True",
                          "geometry['dialog_scroll_width'] <= geometry['dialog_client_width']"])
    require_command(workflow_step(text, 'recording_protocol_preflight'), ['bundle', 'exec', 'rspec',
                            'spec/requests/api/v1/accounts/jrc_contact_center/recording_ticket_filter_spec.rb',
                            '--format', 'progress', '--format', 'json', '--out', '/tmp/call-center-recording-protocol-preflight.json'])


def validate_step_order(text):
    """Step outcomes are available only after their native declaration, within the same job."""
    declared = set()
    for number, line in enumerate(text.splitlines(), 1):
        if line == '    steps:':
            declared = set()
        identifier = re.fullmatch(r'        id: ([A-Za-z_][A-Za-z0-9_-]*)', line)
        if identifier:
            value = identifier.group(1)
            if value in declared:
                raise ValueError(f'duplicate native step ID at line {number}: {value}')
            declared.add(value)
        if line.startswith('        if:'):
            for value in re.findall(r'\bsteps\.([A-Za-z_][A-Za-z0-9_-]*)\.', line):
                if value not in declared:
                    raise ValueError(f'undefined or forward step outcome at line {number}: {value}')


if __name__ == '__main__':
    path = Path(sys.argv[1])
    blocks = validate_source(path.read_text(encoding='utf-8'), str(path))
    validate_owned_ticket_step(path.read_text(encoding='utf-8'))
    validate_completion_gates(path.read_text(encoding='utf-8'))
    validate_step_order(path.read_text(encoding='utf-8'))
    print(f'Compiled {len(blocks)} embedded Python blocks; verified exact completion gates and unchanged upgrade baselines; no commands executed')
