"""Regress the original evidence-manifest indentation failure before expensive CI."""
import unittest
import ast
import hashlib
import json
import textwrap
from unittest.mock import patch
from types import SimpleNamespace
from pathlib import Path
from jrc_call_center_workflow_check import validate_source, validate_owned_ticket_step, validate_completion_gates, validate_step_order, COMPLETION_NATIVE

PREFIX = "          python3 -B - <<'PY'\n"
SUFFIX = "          PY\n"




class WorkflowPythonCheckTest(unittest.TestCase):
    @staticmethod
    def workflow():
        return (Path(__file__).resolve().parents[1] / '.github/workflows/call-center-administration.yml').read_text(encoding='utf8')

    def test_requires_the_new_segment_suite_and_current_team_navigation_inventory(self):
        for old, new in [("'spec/services/jrc_voice_quality/segment_sentiment_spec.rb': 16", "'spec/services/jrc_voice_quality/segment_sentiment_spec.rb': 0"),
                         ("'TeamQueuePolicies.spec.js': 8", "'TeamQueuePolicies.spec.js': 7")]:
            with self.subTest(guard=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))

    def test_requires_bound_segment_and_pause_profile_receipts_in_all_four_modes(self):
        for token in ["segment_source['call_id'] == flow['call_id'] and segment_source['audio_sha256'] == flow['audio_sha256']",
                      "flow['negative_and_critical_visually_distinguished'] is True",
                      "flow['profile_persisted_reopened_and_cancelled_change_preserved'] is True",
                      "flow['creation']['custom_role_ids'] == flow['afterCancel']['custom_role_ids'] == [int(flow['selected_existing_authorized_profile_id'])]"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_accepts_a_valid_block_without_executing_its_import_or_mutation(self):
        text = PREFIX + "          raise RuntimeError('must only compile')\n" + SUFFIX
        self.assertEqual(len(validate_source(text, 'synthetic.yml')), 1)

    def test_compiles_every_block_in_the_file(self):
        block = PREFIX + "          value = 1\n" + SUFFIX
        self.assertEqual(len(validate_source(block + block, 'synthetic.yml')), 2)

    def test_reproduces_original_manifest_unexpected_indent(self):
        text = PREFIX + "          stats = {}\n            assert stats['expected'] == 200\n" + SUFFIX
        with self.assertRaises(IndentationError):
            validate_source(text, 'synthetic.yml')

    def test_rejects_invalid_python_even_when_shell_indentation_is_valid(self):
        with self.assertRaises(SyntaxError):
            validate_source(PREFIX + "          assert [\n" + SUFFIX, 'synthetic.yml')

    def test_rejects_an_unterminated_block(self):
        with self.assertRaisesRegex(ValueError, 'delimiter'):
            validate_source(PREFIX + "          value = 1\n", 'synthetic.yml')

    def test_rejects_unsupported_heredoc_syntax_instead_of_silently_skipping_it(self):
        with self.assertRaisesRegex(ValueError, 'unreviewed'):
            validate_source("          python3 -B - <<PY\n", 'synthetic.yml')

    def test_rejects_an_empty_file_instead_of_claiming_a_zero_block_approval(self):
        with self.assertRaisesRegex(ValueError, 'no reviewed'):
            validate_source('', 'synthetic.yml')


class OwnedRecordingTicketWorkflowTest(unittest.TestCase):
    @staticmethod
    def workflow(database='corporate_gratuity_disposable'):
        return ('      - name: Owned committed Ticket test\n'
                '        id: recording_ticket_concurrency\n'
                '        env:\n'
                f'          POSTGRES_DATABASE: {database}\n'
                '        run: |\n'
                '          bundle exec rspec spec/requests/api/v1/accounts/jrc_contact_center/recording_ticket_intake_concurrency_spec.rb\n')

    def test_accepts_the_already_prepared_owned_database_without_running_anything(self):
        validate_owned_ticket_step(self.workflow())

    def test_reproduces_the_inherited_default_database_failure_before_native_execution(self):
        text = self.workflow().replace('        env:\n          POSTGRES_DATABASE: corporate_gratuity_disposable\n', '')
        with self.assertRaisesRegex(ValueError, 'own disposable'):
            validate_owned_ticket_step(text)

    def test_rejects_a_different_or_real_database(self):
        with self.assertRaisesRegex(ValueError, 'own disposable'):
            validate_owned_ticket_step(self.workflow('not_the_owned_database'))

    def test_does_not_accept_a_duplicate_gate_as_proof(self):
        with self.assertRaisesRegex(ValueError, 'Exactly one'):
            validate_owned_ticket_step(self.workflow() + self.workflow())


class CompletionWorkflowTest(unittest.TestCase):
    @staticmethod
    def workflow():
        return (Path(__file__).resolve().parents[1] / '.github/workflows/call-center-administration.yml').read_text()

    def test_accepts_the_exact_native_and_vue_gates_without_execution(self):
        validate_completion_gates(self.workflow())

    def test_shared_navigation_regressions_cannot_be_removed_or_replaced_by_total_counts(self):
        for token in [
            'app/javascript/dashboard/helper/specs/routeHelpers.spec.js',
            'app/javascript/dashboard/helper/specs/permissionsHelper.spec.js',
            "'/helper/specs/routeHelpers.spec.js': 26",
            "'/helper/specs/permissionsHelper.spec.js': 9",
            "'/jrcContactCenter/navigationPermissions.spec.js': 10",
            "assert len(selected) == 1 and len(selected[0]['assertionResults']) == count",
        ]:
            with self.subTest(required=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'REMOVED_SHARED_NAVIGATION_COVERAGE', 1))

    def test_rejects_the_old_client_inventory_after_two_new_provenance_examples(self):
        text = self.workflow().replace("'spec/services/jrc_voice_quality/openai_client_spec.rb': 18,",
                                       "'spec/services/jrc_voice_quality/openai_client_spec.rb': 11,")
        with self.assertRaisesRegex(ValueError, 'Native completion file/count inventory changed'):
            validate_completion_gates(text)

    def test_refuses_removal_or_conditional_skipping_of_a_required_gate(self):
        for identity in ['word_completion_native', 'word_completion_vue', 'team_queue_schema_reload', 'recording_share_schema_reload',
                         'ending_notification_upgrade']:
            with self.subTest(identity=identity):
                old = f'        id: {identity}\n'
                for replacement in ['', old + '        if: false\n', old + '        continue-on-error: true\n']:
                    with self.assertRaises(ValueError):
                        validate_completion_gates(self.workflow().replace(old, replacement))

    def test_preserves_the_exact_historical_typed_destination_migration_reference(self):
        path = 'db/migrate/20261125060000_create_contact_center_typed_destinations.rb'
        self.assertIn(path, self.workflow())
        for replacement in [path.replace('20261125', '20261131'), path.replace('20261125', '20261132'), '']:
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(path, replacement))

    def test_refuses_weakening_an_exact_count_to_a_lower_bound(self):
        for guard in ["== len(report['examples']) == sum(expected.values()) == 309",
                      "report['numTotalTests'] == report['numPassedTests'] == sum(expected.values()) == 101",
                      "vue['numPassedTests'] == vue['numTotalTests'] == 2942", "len(vue['testResults']) == 220",
                      "summaries['call-center-rspec.json']['example_count'] == 4012",
                      "len(reports_vue[0]['assertionResults']) == 15", "len(native_reports) == 4",
                      "row['denied_without_reports_status'] == 401"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, guard.replace('==', '>=')))

    def test_requires_unified_word_provenance_and_new_template_inventory(self):
        for guard in ['python3 -B script/jrc_call_center_traceability_test.py',
                      'python3 -B script/jrc_call_center_traceability.py',
                      "template_tests = {'IvrFlowEditor.spec.js': 5, 'ivrTemplates.spec.js': 5}"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, ''))

    def test_requires_the_native_decimal_contract_and_actual_rendered_duration(self):
        for guard in ["row['metrics']['tma_seconds'] == '62.5'",
                      "row['native_decimal_string_rendered_as_duration'] is True"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, 'True'))

    def test_requires_all_pause_warning_roles_themes_and_real_contrast(self):
        for old, new in [
            ("len(pause_alerts) == 4", "len(pause_alerts) == 1"),
            ("len(row['contrast']) == 3 and {item['key']", "len(row['contrast']) == 2 and {item['key']"),
            ("'operator-warning', 'supervisor-warning'", "'operator-warning', 'missing-supervisor'"),
            ("assert all(item['ratio'] >= 4.5 for item in row['contrast'])", "assert all(item['ratio'] >= 3 for item in row['contrast'])"),
        ]:
            with self.subTest(old=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))

    def test_preserves_the_added_notification_capture_and_exact_inventory(self):
        guard = "assert len(stages) == len(expected) == len(row['screenshots']) == 24"
        for old, new in [(guard, guard.replace('24', '23')),
                         ("'native-notification-timeline'", "'missing-notification-capture'")]:
            with self.subTest(old=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))

    def test_preserves_expanded_notification_editor_inventory(self):
        for old, new in [("'useEndingAutomationEditor.spec.js': 36", "'useEndingAutomationEditor.spec.js': 29"),
                         ("'EndingAutomationEditor.spec.js': 20", "'EndingAutomationEditor.spec.js': 15"),
                         ("report['numTotalTests'] == report['numPassedTests'] == 141",
                          "report['numTotalTests'] == report['numPassedTests'] == 127")]:
            with self.subTest(old=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))

    def test_preserves_exact_notification_schema_equality_and_isolation(self):
        guards = ["assert all(row['component_hashes'] == stages[0]['component_hashes'] for row in stages)",
                  "['fresh', 'reload', 'populated']",
                  'POSTGRES_DATABASE: jrc_cc_ending_notification_upgrade_synthetic',
                  "row['source_sha'] == os.environ['GITHUB_SHA'] and row['synthetic'] is True and row['receipt_count'] == 0"]
        for guard in guards:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, 'REMOVED'))

    def test_refuses_omitting_the_second_notification_upgrade_execution(self):
        original = self.workflow()
        marker = '        id: ending_notification_upgrade\n'
        position = original.index(marker)
        before, after = original[:position], original[position:]
        mutated = before + after.replace('          bundle exec rails db:migrate\n', '', 1)
        with self.assertRaisesRegex(ValueError, 'idempotence'):
            validate_completion_gates(mutated)

    def test_refuses_reducing_counts_or_omitting_a_source_file(self):
        for old, new in [("'spec/services/jrc_voice_quality/processor_spec.rb': 18", "'spec/services/jrc_voice_quality/processor_spec.rb': 5"),
                         ('spec/services/jrc_voice_quality/processor_spec.rb spec/services/', 'spec/services/'),
                         ('--no-file-parallelism --reporter=default --reporter=json --outputFile=/tmp/call-center-word-completion-vitest.json',
                          '--passWithNoTests --reporter=default --reporter=json --outputFile=/tmp/call-center-word-completion-vitest.json')]:
            with self.subTest(old=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))

    def test_refuses_exported_schema_validation_in_another_database(self):
        text = self.workflow().replace('        id: team_queue_schema_reload\n        env:\n          POSTGRES_DATABASE: jrc_cc_access_schema_reload_synthetic',
                                       '        id: team_queue_schema_reload\n        env:\n          POSTGRES_DATABASE: unowned_database')
        with self.assertRaisesRegex(ValueError, 'strict completion guard'):
            validate_completion_gates(text)

    def test_refuses_missing_migrated_and_reloaded_schema_proofs(self):
        for probe in ['SyntheticTeamQueueSchemaProbe', 'SyntheticRecordingShareSchemaProbe']:
            for stage in ['fresh', 'reload']:
                with self.subTest(probe=probe, stage=stage), self.assertRaises(ValueError):
                    validate_completion_gates(self.workflow().replace(f'JrcContactCenter::{probe}.record("{stage}")', 'removed_probe'))

    def test_requires_all_fifteen_recording_share_capabilities_and_validated_checks(self):
        for guard in ["== len(set(receipt['structure']['capabilities'])) == 15", " and all(row['validated'] for row in receipt['structure']['checks'])"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, ''))

    def test_updates_latest_migration_without_rebasing_the_historical_upgrades(self):
        for threshold in ['20261126193000', '20261127003000']:
            old = f'max(value for value in values if value < {threshold})'
            with self.subTest(threshold=threshold), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, 'max(value for value in values if value < 20261130150000)'))

    def test_requires_both_new_and_historical_migration_uniqueness(self):
        for old in ['values.count(20261202010000) == ', 'values.count(20261130153000) == ', 'values.count(20261130150000) == ', 'values.count(20261127003000) == ',
                    'values.count(20261126193000) == ', '          assert len(values) == len(set(values))\n']:
            with self.subTest(guard=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, ''))

    def test_rejects_reverting_latest_migration_pin_while_preserving_old_upgrade_baselines(self):
        with self.assertRaises(ValueError):
            validate_completion_gates(self.workflow().replace('values[-1] == 20261202010000', 'values[-1] == 20261130153000'))


    def test_preserves_exact_native_ticket_navigation_and_independent_readback(self):
        for token in ["flow['native_route_committed_before_reload'] is True", "flow['independent_readback_status'] == 200"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_all_native_matrix_layouts_and_exact_hidden_selection_save(self):
        for token in ["len(role_layouts) == 4", "geometry['native_keyboard_horizontal_scroll_verified'] is True",
                      "row['selected_permissions_after_filtered_save'] == ['jrc_contact_center_configure', 'jrc_contact_center_view', 'jrc_crm']"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_preserves_native_scoped_customer_fixture_regression(self):
        for token in ["native['summary']['example_count'] == len(native['examples']) == 50",
                      "'spec/services/jrc_contact_center/synthetic_recording_customer_records_seed_spec.rb': 3"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_all_native_absence_outage_and_owned_source_restoration_receipts(self):
        for token in ["len(read_states) == 4", "row['review_count_before'] == row['review_count_after'] and row['writes'] == []",
                      "states['absent']['native_status'] == 422",
                      "states['unavailable']['native_status'] == states['unavailable']['summary_status'] == 503",
                      "row['source_state_restored'] is row['no_queue_or_processing_state_invented'] is True"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_fresh_native_browser_task_link_and_all_race_regressions(self):
        for token in ["len(manual_tasks) == 4", "row['native_browser_task_list_read_after_creation_status'] == 200",
                      "row['native_browser_refreshed_link_id'] == row['receipt']['link_id'] == row['persisted_link']['id']",
                      "'RecordingManualTasks.spec.js': 21"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))



    def test_requires_native_crm_navigation_reload_denial_and_original_status_receipts(self):
        for token in ["native_leads['numPassedTests'] == native_leads['numTotalTests'] == 43",
                      "Path(row['name']).name == 'nativeNavigation.spec.js'",
                      "vue['numTotalTests'] == vue['numPassedTests'] == 72", "'ContextRecordPanels.spec.js': 11",
                      "destination['detail_status'] == destination['reload_status'] == 200 and destination['denied_status'] == 401",
                      "destination['commercial_status_label'] == 'Aberto' and destination['original_status_preserved'] is True",
                      "destination['private_other_owner_and_project_omitted'] is True"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_exact_native_crm_selection_and_revocation_receipts(self):
        for token in ["row['selected_permissions_after_filtered_save'] == ['jrc_contact_center_configure', 'jrc_contact_center_view', 'jrc_crm']",
                      "row['native_CRM_permission'] == {'before': 401, 'explicitly_selected': True, 'after': 200, 'restored': 401}"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_native_confidence_source_warning_and_actual_contrast_without_sentiment_inference(self):
        for token in ["confidence['value'] == 'baixa' and confidence['sentiment_confidence'] is None",
                      "confidence['source_reported_low_confidence_visible'] is confidence['no_inferred_threshold_or_action'] is True",
                      "provenance['source_id'] == original_revision['original']['id']",
                      "provenance['source_state'] == original_revision['original'].get('status')",
                      "provenance['source_sha256'] == original_revision['source_sha256']",
                      "confidence['contrast']['ratio'] >= 4.5", "'RecordingAnalysis.spec.js': 20",
                      "report['numTotalTests'] == report['numPassedTests'] == 581"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_actual_native_popup_width_tabs_and_mobile_bounds(self):
        for token in ["0 <= popup['left'] < popup['right'] <= popup['viewport_width'] and popup['horizontal_overflow'] is False",
                      "960 <= popup['width'] <= 1024 and popup['tab_rows'] == 1",
                      "popup['viewport_width'] == 390 and popup['width'] <= 390"]:
            with self.subTest(guard=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_actual_server_denial_to_remove_scoped_filter_names(self):
        for guard in ["flow['actual_UI_denied_unit_status'] == 404 and flow['actual_UI_filter_names_withdrawn_after_server_denial'] is True",
                      "flow['actual_UI_explicit_clear_recovery_status'] == 200 and flow['actual_UI_filter_names_reloaded_after_explicit_clear'] is True"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, 'True'))



    def test_rejects_old_308_browser_count_before_the_four_speech_configuration_cases(self):
        with self.assertRaises(ValueError):
            validate_completion_gates(self.workflow().replace("assert stats['expected'] == 312", "assert stats['expected'] == 308"))

    def test_requires_all_old_browser_cases_and_new_native_people_shape_and_concurrency_examples(self):
        for guard in ["assert stats['expected'] == 312", "'AcwRuleTarget.spec.js': 12", "'useScopedRecordings.spec.js': 64",
                      "'spec/requests/api/v1/accounts/jrc_contact_center/recording_filter_shapes_spec.rb': 28",
                      "'spec/requests/api/v1/accounts/jrc_contact_center/recording_people_filters_spec.rb': 8",
                      '"spec/requests/api/v1/accounts/jrc_contact_center/recording_quality_report_concurrency_spec.rb":4']:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, 'True'))

    def test_requires_native_last_attendant_current_team_authority_and_exact_CSV_receipts(self):
        for guard in ["flow['native_lookup_ids'] == [flow['last_attendant_id']]",
                      "flow['previous_attendant_status'] == 200 and flow['previous_attendant_total'] == 0",
                      "flow['team_semantics'] == 'current_queue_links_not_historical_team'",
                      "flow['team_requires_native_authority_status'] == flow['foreign_account_status'] == 401",
                      "sorted(ids) == sorted(csv['ids']) and csv['actual_UI_download'] is True",
                      "hashlib.sha256(Path(csv['file']).read_bytes()).hexdigest() == csv['sha256']"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, 'True'))


    def test_requires_native_protocol_examples_instead_of_only_browser_or_mock_evidence(self):
        for token in ["'spec/requests/api/v1/accounts/jrc_contact_center/recording_protocol_automation_spec.rb': 1",
                      '"spec/requests/api/v1/accounts/jrc_contact_center/recording_ticket_filter_concurrency_spec.rb":1',
                      "Path('/tmp/call-center-recording-protocol-preflight.json').read_text()"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_requires_protocol_cohort_identity_and_independent_destination_denial(self):
        for token in ["flow['native_protocol_semantics'] == 'linked_Service_Desk_Ticket_number'",
                      "flow['native_filtered_ids'] == [flow['recording_id']] and flow['native_quality_universe'] == 1",
                      "flow['independent_Service_Desk_denial_status'] == 401 and flow['reports_permission_not_granted'] is True",
                      "flow['actual_UI_denial_status'] == 401 and flow['explicit_denied_filter_recovery_total'] == 21"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_requires_native_customer_company_picker_and_persisted_authorized_cohort(self):
        for token in ["flow['current_Cadastro_Mestre_company_id'].isdigit() and flow['actual_native_company_picker_used'] is True",
                      "flow['company_filter_persisted_after_reload_and_explicitly_cleared'] is True",
                      "flow['independent_Cadastro_Mestre_denial_status'] == 401"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_native_transcript_probe_observes_the_actual_nested_quality_review_route(self):
        root = Path(__file__).resolve().parents[1]
        probe = (root / 'tests/playwright/tests/e2e/ui/call-center-quality-read-state-native.mjs').read_text()
        client = (root / 'app/javascript/dashboard/api/jrcContactCenter.js').read_text()
        routes = (root / 'config/routes/jrc_contact_center.rb').read_text()
        self.assertIn('const quality = `${root}/${record.id}/quality_review`;', probe)
        self.assertIn('const transcript = `${quality}/transcript`;', probe)
        self.assertNotIn('const transcript = `${root}/${record.id}/transcript`;', probe)
        self.assertIn('/quality_review/transcript`', client)
        self.assertIn("resource :quality_review", routes)
        self.assertIn('get :transcript', routes)

    def test_requires_native_processing_state_scope_real_concurrency_and_all_prior_availability_surfaces(self):
        for token in ["'spec/services/jrc_contact_center/recording_processing_state_spec.rb': 6",
                      "'spec/services/jrc_voice_quality/call_processing_reader_spec.rb': 8",
                      "'spec/requests/api/v1/accounts/jrc_contact_center/quality_review_concurrency_spec.rb': 4",
                      "len(row['observations']) == 5 and set(states) == {'absent', 'unavailable', 'processando', 'erro', 'concluido'}",
                      "states['absent']['processing_observation']['actual_api_state'] == 'not_reported'",
                      "processing['actual_api_state'] == processing['native_UI_state'] == mode",
                      "processing['actual_account_id'] == row['account_id'] and processing['actual_recording_id'] == row['recording_id']",
                      "len(row['screenshots']) == 18 and set(row['screenshots']) == expected_states"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_native_relationship_navigation_requires_the_selected_agenda_record_heading(self):
        root = Path(__file__).resolve().parents[1]
        probe = (root / 'tests/playwright/tests/e2e/ui/call-center-recording-relationship-native.mjs').read_text()
        native = (root / 'app/javascript/dashboard/routes/dashboard/crm/components/shared/AgendaRecord.vue').read_text()
        self.assertIn("const selectedActivityHeading = page.getByRole('heading', {", probe)
        self.assertIn('name: title,\n      level: 2,\n      exact: true,', probe)
        self.assertEqual(probe.count('await expect(selectedActivityHeading).toBeVisible();'), 2)
        self.assertNotIn('page.getByText(title, { exact: true })', probe)
        self.assertIn('<h2 class="text-lg font-semibold">{{ record.title }}</h2>', native)
        self.assertIn("await expect(page.getByTestId('activity-title')).toHaveValue(title);", probe)
        self.assertIn('.toBe(receipt.activity_id);', probe)

    def test_requires_exact_new_export_audits_without_hiding_existing_history_or_duplicates(self):
        for token in ["len(csv['native_export_audit_ids']) == len(set(csv['native_export_audit_ids'])) == 2",
                      "set(csv['native_export_audit_ids']).isdisjoint(csv['previous_native_export_audit_ids'])",
                      "csv['previous_native_export_audits_preserved_unchanged'] is True",
                      "csv['audit_scope'] == 'exact_new_events_since_owned_scenario_baseline'"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_individual_native_permission_rows_and_four_mode_team_geometry(self):
        for token in ["permissions = geometry['native_permission_rows']",
                      "grant['input_values'] == grant['operation_values'] == [grant['permission']]",
                      "grant['visible_label'] == grant['accessible_label'] and grant['visible_label'].strip()",
                      "len(team_layouts) == 4",
                      "960 <= geometry['width'] <= 1024 and geometry['tab_rows'] == 1",
                      "row['explicit_cancel_preserved_native_team'] is row['no_automatic_participation_granted'] is True"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_native_team_queue_navigation_without_granting_participation(self):
        for token in ["len(team_queue_navigation) == 4",
                      "row['route_query']['queues_tab'] == 'queues' and row['route_query']['queues_q'] == row['queue_name']",
                      "row['route_query']['queues_page'] == '1' and 'queues_status' not in row['route_query']",
                      "row['route_query']['teams_q'] == row['team_return_context_preserved'] and row['team_return_context_preserved']",
                      "row['native_list_GET_status'] == 200 and row['native_queue_editor_opened'] is True",
                      "row['unscoped_team_link_rejected_status'] == 422 and row['unscoped_team_link_reason'] == 'ineligible_team_queue'",
                      "coverage['scope'] == 'BUSINESS_UNIT' and str(coverage['team_id']) == row['team_id']",
                      "row['queue_membership_count_before'] == row['queue_membership_count_after']",
                      "row['horizontal_overflow'] is row['external_PABX_homologated'] is False"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_the_real_persisted_action_plan_before_the_native_history_in_all_modes(self):
        for token in ["layout = row['actionPlanLayout']",
                      "layout['plan_before_history'] is layout['plan_above_history'] is True and layout['native_task_count'] == 1"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_all_four_editor_configuration_images_including_notifications(self):
        workflow = self.workflow()
        start = workflow.index('          for flow in ending_editor_flows:\n              expected_configuration_images =')
        end = workflow.index('          scoped_flows =', start)
        code = compile(textwrap.dedent(workflow[start:end]), 'owned-configuration-image-gate', 'exec')
        stages = ['ending-automation-fields', 'ending-automation-project', 'ending-automation-project-actions',
                  'ending-notification-configuration']
        names = [f'.codex/call-center-native-e2e/desktop-light-{stage}.png' for stage in stages]
        files = dict.fromkeys(names, b'\x89PNG\r\n\x1a\n')
        env = {'ending_editor_flows': [{'project': 'desktop-light', 'configuration_screenshots': names}],
               'Path': lambda name: SimpleNamespace(is_file=lambda: name in files, read_bytes=lambda: files[name])}
        exec(code, env)
        for invalid in [names[:3], names[:3] + [names[0]], names[:3] + [names[3].replace('desktop-light', 'mobile-dark')]]:
            with self.subTest(images=invalid), self.assertRaises(AssertionError):
                exec(code, {**env, 'ending_editor_flows': [{'project': 'desktop-light', 'configuration_screenshots': invalid}]})
        files[names[3]] = b'not a PNG'
        with self.assertRaises(AssertionError):
            exec(code, env)
        files.pop(names[3])
        with self.assertRaises(AssertionError):
            exec(code, env)
        # The original failure rejected this valid four-image receipt merely because it expected three.
        files[names[3]] = b'\x89PNG\r\n\x1a\n'
        old = compile("for flow in ending_editor_flows:\n assert len(flow['configuration_screenshots']) == 3\n", 'old-three-image-gate', 'exec')
        with self.assertRaises(AssertionError):
            exec(old, env)

    def test_cannot_remove_notification_or_original_configuration_image_evidence(self):
        for token in ["len(flow['configuration_screenshots']) == 4 and set(flow['configuration_screenshots']) == expected_configuration_images",
                      "'ending-notification-configuration'", "for path in expected_configuration_images"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_the_six_real_native_lead_files_without_relaxing_the_43_cases(self):
        workflow = self.workflow()
        start = workflow.index('          expected_native_lead_files =')
        end = workflow.index('          history_navigation =', start)
        code = compile(textwrap.dedent(workflow[start:end]), 'owned-native-lead-file-gate', 'exec')
        counts = {'nativeNavigation.spec.js': 6, 'LeadCreateAuthority.spec.js': 7, 'LeadCreateModal.spec.js': 4,
                  'LeadHistoryNavigation.spec.js': 9, 'LeadNativeActions.spec.js': 11, 'LeadsIndex.spec.js': 6}
        rows = [{'name': name, 'status': 'passed', 'assertionResults': [{'status': 'passed', 'failureMessages': []} for _ in range(count)]}
                for name, count in counts.items()]
        env = {'native_leads': {'testResults': rows}, 'Path': Path}
        exec(code, env)
        with self.assertRaises(AssertionError):
            exec(compile("assert len(native_leads['testResults']) == 5", 'old-five-file-gate', 'exec'), env)
        for invalid in [rows[:5], rows[:5] + [rows[0]]]:
            with self.subTest(files=[row['name'] for row in invalid]), self.assertRaises(AssertionError):
                exec(code, {**env, 'native_leads': {'testResults': invalid}})
        changed = [{**row, 'assertionResults': list(row['assertionResults'])} for row in rows]
        changed[0]['assertionResults'][0] = {'status': 'pending', 'failureMessages': []}
        with self.assertRaises(AssertionError):
            exec(code, {**env, 'native_leads': {'testResults': changed}})
        for token in ["len(native_leads['testResults']) == len(native_lead_files) == 6 and native_lead_files == expected_native_lead_files",
                      "'LeadCreateAuthority.spec.js': 7", "'LeadNativeActions.spec.js': 11"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_preserves_four_distinct_audit_accounts_and_actual_foreign_native_denial(self):
        for token in ["len({row['account_id'] for row in audit_references}) == 4",
                      "flow['isolated_mode_account'] is True and flow['actual_foreign_account_id'] != flow['account_id']",
                      "flow['actual_foreign_account_status'] == 401"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))
        root = Path(__file__).resolve().parents[1]
        seed = (root / 'script/jrc_call_center_e2e_seed.rb').read_text(encoding='utf-8')
        self.assertIn('session[:audit_targets] = JrcContactCenter::SyntheticIvrSeed.call(projects: access_targets.keys)', seed)
        probe = (root / 'tests/playwright/tests/e2e/ui/call-center-native.spec.ts').read_text(encoding='utf-8')
        self.assertIn("session.audit_targets[info.project.name].administrator", probe)
        self.assertIn("const target = session.audit_targets[suffix];", probe)
        self.assertIn("expect(foreignRead.status()).toBe(401);", probe)


    def test_matrix_digest_uses_its_own_path_after_a_protocol_source_dictionary_exists(self):
        text = self.workflow()
        blocks = validate_source(text, 'owned-workflow.yml')
        sources = [textwrap.dedent('\n'.join(text.splitlines()[block['line']:block['end'] - 1])) for block in blocks]
        source = next(value for value in sources if "source_matrix_path = Path('docs/jrc_contact_center/stages_0_2_review_20261116.json')" in value)
        tree = ast.parse(source)
        assignment = next(row for row in tree.body if isinstance(row, ast.Assign)
                          and any(isinstance(target, ast.Name) and target.id == 'source_matrix_path' for target in row.targets))
        evidence = next(row.value for row in tree.body if isinstance(row, ast.Assign)
                        and any(isinstance(target, ast.Name) and target.id == 'evidence' for target in row.targets))
        digest = next(value for key, value in zip(evidence.keys, evidence.values) if isinstance(key, ast.Constant) and key.value == 'source_matrix_sha256')
        raw = b'SYNTHETIC exact matrix bytes'
        env = {'Path': lambda _: SimpleNamespace(read_bytes=lambda: raw), 'hashlib': hashlib}
        exec(compile(ast.Module(body=[assignment], type_ignores=[]), 'owned-matrix-path', 'exec'), env)
        env['source'] = {'project': 'SYNTHETIC protocol source dictionary'}
        result = eval(compile(ast.Expression(digest), 'owned-matrix-digest', 'eval'), env)
        self.assertEqual(result, hashlib.sha256(raw).hexdigest())
        with self.assertRaises(AttributeError):
            eval("hashlib.sha256(source.read_bytes()).hexdigest()", env)
        for token in ["source_matrix_path = Path('docs/jrc_contact_center/stages_0_2_review_20261116.json')",
                      "matrix = json.loads(source_matrix_path.read_text())",
                      "'source_matrix_sha256': hashlib.sha256(source_matrix_path.read_bytes()).hexdigest()"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_four_native_relationship_creation_correlations_and_unchanged_single_activity(self):
        for token in ["len(relationship_flows) == 4",
                      "correlation['reported_request_id'] == correlation['submitted_request_id']",
                      "row['native_after']['activity_count'] == 1 and row['errors'] == row['prohibited'] == []"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_actual_heading_color_and_both_valid_opaque_gradient_stop_contrasts(self):
        for token in ["header = row['header_contrast']",
                      "header['foreground'] == [255, 255, 255, 255] and 'linear-gradient' in header['background_image']",
                      "stop['valid_color'] is True and stop['source'] and stop['color'][3] == 255 and stop['ratio'] >= 4.5"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_fixture_preserves_native_portuguese_direction_without_replacing_select_css(self):
        root = Path(__file__).resolve().parents[1]
        fixture = (root / 'tests/playwright/fixtures/call-center-native/index.html').read_text(encoding='utf-8')
        self.assertIn('<html lang="pt-BR" dir="ltr">', fixture)
        app = (root / 'app/javascript/dashboard/App.vue').read_text(encoding='utf-8')
        self.assertIn(":dir=\"isRTL ? 'rtl' : 'ltr'\"", app)
        for token in ["direction = row['native_direction']",
                      "direction['language'] == 'pt-BR' and direction['explicit_direction'] == 'ltr' and len(direction['selects']) >= 3",
                      "select['background_x'] != '0%' and select['background_y'] == '50%'"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_existing_recording_library_return_capture_and_all_five_prior_quality_surfaces(self):
        for token in ["['period', 'page2', 'negative', 'details', 'readonly', 'native-recordings-return']",
                      "assert len(row['screenshots']) == 6 and set(row['screenshots']) == expected"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))
        root = Path(__file__).resolve().parents[1]
        probe = (root / 'tests/playwright/tests/e2e/ui/call-center-recording-quality-report-native.mjs').read_text(encoding='utf-8')
        self.assertIn("await capture('native-recordings-return');", probe)
        self.assertLess(probe.index('await recordingsLink.click();'), probe.index("await capture('native-recordings-return');"))


    def test_requires_actual_last_attendant_row_identity_after_native_reload_and_quality_navigation(self):
        for token in ["attendant = flow['native_row_attendant']",
                      "attendant['id'] == flow['last_attendant_id'] and attendant['name'] and attendant['initial_rows'] == 20",
                      "attendant['quality_page'] == 1 and attendant['quality_rows'] == 20",
                      "len(attendant['quality_row_ids']) == len(set(attendant['quality_row_ids'])) == 20",
                      "set(attendant['quality_row_ids']) < set(flow['native_filtered_ids'])",
                      "attendant['actual_UI_matches_lookup_after_reload_and_quality'] is True"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_requires_local_native_accessible_labels_and_keeps_real_dialog_overflow_rejection(self):
        for token in ["grant['accessible_label_position'] == 'absolute' and grant['accessible_label_parent_position'] == 'relative'",
                      "grant['accessible_label_local_containing_block'] is True",
                      "geometry['dialog_scroll_width'] <= geometry['dialog_client_width']"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))
        root = Path(__file__).resolve().parents[1]
        probe = (root / 'tests/playwright/tests/e2e/ui/call-center-native.spec.ts').read_text(encoding='utf-8')
        self.assertIn('expect(containment.scroll_width <= containment.client_width).toBe(true);', probe)
        self.assertIn('label.offsetParent === label.parentElement', probe)

    def test_native_completion_executes_the_exact_309_case_gate_and_rejects_the_old_240_231_230_115_and_90_totals(self):
        text = self.workflow()
        lines = text.splitlines()
        sources = [textwrap.dedent('\n'.join(lines[row['line']:row['end'] - 1]))
                   for row in validate_source(text, 'owned-workflow.yml')]
        source = next(value for value in sources if "Path('/tmp/call-center-word-completion-rspec.json').read_text()" in value)
        code = compile(source, 'native-completion-report-gate', 'exec')
        examples = [{'id': f'{path}[{index}]', 'file_path': './' + path, 'status': 'passed'}
                    for path, count in COMPLETION_NATIVE.items() for index in range(count)]
        self.assertEqual(sum(COMPLETION_NATIVE.values()), 309)
        summary = {'example_count': 309, 'failure_count': 0, 'pending_count': 0, 'errors_outside_of_examples_count': 0}
        report = {'summary': summary, 'examples': examples}
        with patch.object(Path, 'read_text', return_value=json.dumps(report)):
            exec(code, {})
            for obsolete in [308, 302, 301, 252, 240, 231, 230, 217, 216, 215, 193, 145, 132, 131, 125, 115, 90]:
                with self.subTest(obsolete=obsolete), self.assertRaises(AssertionError):
                    exec(compile(source.replace('== 309', f'== {obsolete}'), 'original-stale-native-count', 'exec'), {})
        invalid = [
            {'summary': {**summary, 'example_count': 230}, 'examples': examples},
            {'summary': summary, 'examples': examples[:-1]},
            {'summary': summary, 'examples': examples[:-1] + [examples[0]]},
            {'summary': summary, 'examples': [{**examples[0], 'file_path': './spec/unreviewed_spec.rb'}, *examples[1:]]},
            *[{'summary': summary, 'examples': [{**examples[0], 'status': state}, *examples[1:]]}
              for state in ['failed', 'pending']],
            *[{'summary': {**summary, key: 1}, 'examples': examples}
              for key in ['failure_count', 'pending_count', 'errors_outside_of_examples_count']],
        ]
        for value in invalid:
            with self.subTest(summary=value['summary']), patch.object(Path, 'read_text', return_value=json.dumps(value)):
                with self.assertRaises(AssertionError):
                    exec(code, {})
        for guard in ["== len(report['examples']) == sum(expected.values()) == 309",
                      "assert len({row['id'] for row in report['examples']}) == 309"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(text.replace(guard, guard.replace('309', '90')))

    def test_requires_actual_fresh_and_reload_synthesis_schema_receipts(self):
        for token in ["SyntheticSynthesisSchemaProbe.record(\"fresh\")","SyntheticSynthesisSchemaProbe.record(\"reload\")","assert {row['stage'] for row in synthesis_schema} == {'fresh', 'reload'}","assert all(row['source_sha'] == os.environ['GITHUB_SHA'] and row['schema_verified'] is True for row in synthesis_schema)","assert len({row['schema_token'] for row in synthesis_schema}) == 1","assert len({row['sql_source_SHA256'] for row in synthesis_schema}) == 1","assert all(len(row['stored_tokens']) == 2 and set(row['stored_tokens'].values()) == {row['schema_token']} for row in synthesis_schema)"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_requires_current_native_human_review_scope_without_replacing_original_sentiment_or_screenshots(self):
        for token in ["reviewed_list['actual_GET_status'] == 200 and reviewed_list['recording_id'] == row['recording_id']",
                      "reviewed_list['human_review'] == {'revision': row['native']['actual_native_revisions'][-1]['revision']} == {'revision': 3}",
                      "reviewed_list['original_sentiment'] == 'positivo' and reviewed_list['original_score'] == 0",
                      "reviewed_list['actual_UI_after_reload'] is reviewed_list['native_listener_without_review_permission'] is True",
                      "reviewed_list['contrast']['ratio'] >= 4.5",
                      "len(stages) == len(expected) == len(row['screenshots']) == 24",
                      "'existing-native-ending-context-reloaded', 'native-list-human-review']",
                      'recording_quality_reports_spec.rb":25']:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_requires_the_same_actual_native_attendant_in_both_recording_dialog_headers(self):
        for token in ["native_attendant['actual_native_recording_GET_status'] == 200 and native_attendant['recording_id'] == row['recording_id']",
                      "native_attendant['id'] and native_attendant['name']",
                      "native_attendant['details_UI_matches_native_DTO'] is native_attendant['review_UI_matches_native_DTO'] is True"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_requires_selected_recording_zip_scopes_integrity_review_and_real_native_contention(self):
        for token in [
            "'spec/requests/api/v1/accounts/jrc_contact_center/recording_archives_spec.rb': 22",
            "'spec/requests/api/v1/accounts/jrc_contact_center/recording_archive_concurrency_spec.rb': 3",
            "'/jrcContactCenter/composables/useRecordingArchive.spec.js': 23",
            "assert len(archives) == 4 and {row['project'] for row in archives} == expected_projects",
            "len(flow['selection']) == len(flow['manifest']['items']) == len(flow['native_audit_receipts']) == 2",
            "flow['viewer_without_download_status'] == 401 and flow['mixed_denied_unit_status'] == 404",
            "flow['explicit_review_before_request'] is flow['single_UI_request_and_delivery'] is True",
        ]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))

    def test_requires_the_exact_timed_audio_binding_without_replacing_the_missing_timing_case(self):
        for token in [
            'synthetic_recorded_call_quality_spec.rb":8',
            "assert len(timed_transcripts) == 4 and {row['project'] for row in timed_transcripts} == expected_projects",
            "flow['actual_duration_seconds'] == 90 and abs(flow['actual_seek_seconds'] - 85) < flow['seek_tolerance_seconds'] == 0.05",
            "flow['disabled_until_exact_audio_bound'] is flow['source_and_audio_hash_match'] is True",
            "flow['seek_did_not_start_playback_or_bypass_audit'] is flow['current_segment_highlighted'] is True",
            "len(set(flow['native_transcript_audit_ids'])) == len(flow['native_transcript_audit_ids']) == 2",
        ]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_keeps_all_recording_preflight_cases_and_runs_them_before_the_broad_ruby_gate(self):
        for token in ["expected.update({'useRecordingArchive.spec.js': 23})", "len(report['testResults']) == 35"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))
        workflow = self.workflow()
        name = '      - name: Focused native recordings selection, shared player and retained ACW target controls'
        begin = workflow.index(name)
        end = workflow.index('      - name:', begin + len(name))
        block = workflow[begin:end]
        changed = workflow[:begin] + workflow[end:] + '\n' + block
        with self.assertRaises(ValueError):
            validate_completion_gates(changed)


    def test_timed_source_case_is_required_in_both_quality_review_inventories(self):
        token = "'spec/services/jrc_contact_center/synthetic_recorded_call_quality_spec.rb': 8"
        workflow = self.workflow()
        self.assertEqual(workflow.count(token), 2)
        for position in (0, 1):
            offset = workflow.index(token) if position == 0 else workflow.rindex(token)
            changed = workflow[:offset] + workflow[offset:].replace(token, token[:-1] + '7', 1)
            with self.subTest(position=position), self.assertRaises(ValueError):
                validate_completion_gates(changed)


    def test_requires_native_audit_and_query_cases_in_both_inventories_and_the_actual_command(self):
        workflow = self.workflow()
        for path, count in [('spec/requests/api/v1/accounts/jrc_contact_center/recording_native_context_spec.rb', 9),
                            ('spec/services/jrc_customers/timeline_query_spec.rb', 4)]:
            token = f"'{path}': {count}"
            self.assertEqual(workflow.count(token), 2)
            for position in (0, 1):
                offset = workflow.index(token) if position == 0 else workflow.rindex(token)
                changed = workflow[:offset] + workflow[offset:].replace(token, f"'{path}': {count - 1}", 1)
                with self.subTest(path=path, position=position), self.assertRaises(ValueError):
                    validate_completion_gates(changed)
        command = 'bundle exec rspec spec/services/jrc_customers/timeline_query_spec.rb '
        with self.assertRaises(ValueError):
            validate_completion_gates(workflow.replace(command, 'bundle exec rspec '))


    def test_requires_real_native_play_pause_speed_and_volume_controls(self):
        for token in [
            "controls['playback_rate'] == 1.5 and abs(controls['volume'] - 0.4) < 0.0001",
            "0.05 < controls['played_seconds'] < 90 and controls['paused_after_click'] is True",
        ]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


    def test_all_native_failure_diagnostics_reference_preceding_declared_steps(self):
        validate_step_order(self.workflow())

    def test_rejects_the_original_forward_reference_in_failure_diagnostics(self):
        text = "    steps:\n      - name: diagnostic\n        if: failure() && steps.later.outcome == 'failure'\n      - name: native test\n        id: later\n"
        with self.assertRaisesRegex(ValueError, 'forward step outcome'):
            validate_step_order(text)

    def test_rejects_unknown_outcomes_without_silently_dropping_their_checks(self):
        with self.assertRaisesRegex(ValueError, 'undefined or forward'):
            validate_step_order("    steps:\n      - name: diagnostic\n        if: failure() && steps.unknown.outcome == 'failure'\n")

    def test_rejects_duplicate_native_ids_and_keeps_job_boundaries_independent(self):
        text = "    steps:\n      - name: test\n        id: native\n"
        validate_step_order(text + "    steps:\n      - name: other job\n        id: native\n")
        with self.assertRaisesRegex(ValueError, 'duplicate native step ID'):
            validate_step_order(text + "      - name: duplicate\n        id: native\n")



    def test_requires_the_real_native_nico_session_lock_suite_and_expanded_processor_cases(self):
        for old, new in [("'spec/services/jrc_voice_quality/call_processing_lock_spec.rb': 6",
                          "'spec/services/jrc_voice_quality/call_processing_lock_spec.rb': 0"),
                         ("'spec/services/jrc_voice_quality/processor_spec.rb': 18",
                          "'spec/services/jrc_voice_quality/processor_spec.rb': 7")]:
            with self.subTest(case=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))


    def test_requires_exact_supabase_call_binding_coverage_without_replacing_it_by_a_total(self):
        path = 'spec/services/jrc_voice_quality/supabase_client_scope_spec.rb'
        for old, new in [(path + ' spec/services/', 'spec/services/'),
                         ("'" + path + "': 13", "'" + path + "': 7")]:
            with self.subTest(case=old), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(old, new))

    def test_requires_all_account_speech_contract_suites_and_their_exact_native_counts(self):
        for path, count in [
            ('spec/services/jrc_ai/speech_synthesis/configuration_spec.rb', 15),
            ('spec/services/jrc_ai/speech_synthesis/request_spec.rb', 18),
            ('spec/services/jrc_contact_center/audio_synthesis_generation_spec.rb', 18),
            ('spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_operations_spec.rb', 17),
            ('spec/services/jrc_contact_center/audio_synthesis_request_constraints_spec.rb', 11),
            ('spec/services/jrc_contact_center/ivr_draft_write_synthesis_spec.rb', 6),
            ('spec/services/jrc_contact_center/audio_synthesis_generation_concurrency_spec.rb', 3),
            ('spec/services/jrc_contact_center/audio_synthesis_client_spec.rb', 17),
        ]:
            for old, new in [(path + ' ', ''),
                             (f"'{path}': {count}", f"'{path}': {count - 1}")]:
                with self.subTest(path=path, change=old), self.assertRaises(ValueError):
                    validate_completion_gates(self.workflow().replace(old, new))

    def test_requires_native_recording_input_and_processor_regressions_without_fake_urls(self):
        for path, count in [
            ('spec/services/jrc_contact_center/nico_recording_source_spec.rb', 15),
            ('spec/services/jrc_contact_center/nico_recording_processor_spec.rb', 9),
            ('spec/requests/api/v1/accounts/jrc_ai/speech_configurations_spec.rb', 21),
            ('spec/requests/api/v1/accounts/jrc_ai/speech_configuration_concurrency_spec.rb', 2),
            ('spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_configuration_spec.rb', 12),
        ]:
            for old, new in [(path + ' ', ''), (f"'{path}': {count}", f"'{path}': {count - 1}")]:
                with self.subTest(path=path, change=old), self.assertRaises(ValueError):
                    validate_completion_gates(self.workflow().replace(old, new))


if __name__ == '__main__':
    unittest.main()
