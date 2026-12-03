"""Regress the original evidence-manifest indentation failure before expensive CI."""
import unittest
from pathlib import Path
from jrc_call_center_workflow_check import validate_source, validate_owned_ticket_step, validate_completion_gates

PREFIX = "          python3 -B - <<'PY'\n"
SUFFIX = "          PY\n"


class WorkflowPythonCheckTest(unittest.TestCase):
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

    def test_rejects_the_old_client_inventory_after_two_new_provenance_examples(self):
        text = self.workflow().replace("'spec/services/jrc_voice_quality/openai_client_spec.rb': 13,",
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

    def test_refuses_weakening_an_exact_count_to_a_lower_bound(self):
        for guard in ["== len(report['examples']) == sum(expected.values()) == 90",
                      "report['numTotalTests'] == report['numPassedTests'] == sum(expected.values()) == 100",
                      "vue['numPassedTests'] == vue['numTotalTests'] == 2757", "len(vue['testResults']) == 210"]:
            with self.subTest(guard=guard), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(guard, guard.replace('==', '>=')))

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
        guard = "assert len(stages) == len(expected) == len(row['screenshots']) == 23"
        for old, new in [(guard, guard.replace('23', '22')),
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
        for old, new in [("'spec/services/jrc_voice_quality/processor_spec.rb': 6", "'spec/services/jrc_voice_quality/processor_spec.rb': 5"),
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
                      "confidence['contrast']['ratio'] >= 4.5", "'RecordingAnalysis.spec.js': 15",
                      "report['numTotalTests'] == report['numPassedTests'] == 535"]:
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


    def test_requires_all_old_browser_cases_and_new_native_people_shape_and_concurrency_examples(self):
        for guard in ["assert stats['expected'] == 308", "'AcwRuleTarget.spec.js': 12", "'useScopedRecordings.spec.js': 62",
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


    def test_requires_the_real_persisted_action_plan_before_the_native_history_in_all_modes(self):
        for token in ["layout = row['actionPlanLayout']",
                      "layout['plan_before_history'] is layout['plan_above_history'] is True and layout['native_task_count'] == 1"]:
            with self.subTest(token=token), self.assertRaises(ValueError):
                validate_completion_gates(self.workflow().replace(token, 'True'))


if __name__ == '__main__':
    unittest.main()
