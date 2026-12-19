"""Verify independently completed, exact revision preview runs before the offline build."""
from collections import Counter
import hashlib, io, json, os, re, stat, subprocess, sys, zipfile
from pathlib import Path
from upload_private import API, REPO, RELEASE, api, denied, recover
from verify_native_evidence import verify_native, verify_vue, verify_chrome

PINS={"prepare":{"run":50151648100,"sha":"2bf210619f4759f75839af6fcac854c06301fbbb","branch":"codex/control-desk-visual-native-ci-20261217","job":"native_preparation","phase":"preparation","source":"397484633661032550b5b30e5092f9a0a41fc9f4","asset_id":897729636,"sha256":"e600c71ecd6cdaa633bb2c1d97fa1b4e25cb573382b7977cefd31b6c03f85d30","bytes":1712143,"required_steps":["Validate immutable infrastructure, scripts and capacity","Signed HTTPS Ubuntu dependencies in the disposable runner","Real installation, populated upgrade, idempotence, schema and authorization","Commit only the generated proven product schema and manifests","Preserve synthetic reports only in the restricted draft and verify recovery"]},"browser":{"run":50477735763,"sha":"d0efbd4dc28d2ce155b0f0a7e55312255eadd42d","branch":"codex/control-desk-visual-browser-ci-20261217","job":"browser_validation","phase":"native","source":"f4bbc75dd8647b509f9e596de409662881a9a3b1","asset_id":905573897,"sha256":"ec802fc361ed1a60dbbe3e385cdccd745cfa8ed5be021011ab5b5210262a5398","bytes":233233,"required_steps":["Validate immutable infrastructure, scripts and capacity","Signed HTTPS Ubuntu dependencies in the disposable runner","Confirm effective host and process memory before regressions","Frozen public frontend dependencies","Own bounded audio tools for the existing native tests","Guarded real assets and disposable candidate schema","Synthetic local Rails and isolated Vite preview","Verify Chrome bootstrap and four desktop and mobile profiles","Preserve current synthetic diagnostics privately and verify recovery","Check exact account catalog, role changes and restricted direct routes"]},"public":{"run":50163904530,"sha":"511288fc1ee983a4c6695aff6585472bc7926125","branch":"codex/control-desk-visual-validation-ci-20261217","job":"native_validation","phase":"native","source":"f6748668e1fbdc1a4188575bb734606dd0275547","asset_id":898112918,"sha256":"d9d55afe36b6b11315c93cb7f3dd5565d1090f9f126c0a6219f099e2d92d1184","bytes":1051904,"required_steps":["Validate immutable infrastructure, scripts and capacity","Signed HTTPS Ubuntu dependencies in the disposable runner","Confirm effective host and process memory before regressions","Frozen public frontend dependencies","Own bounded audio tools for the existing native tests","Reload proven schema only into the four owned synthetic databases","Lint, original migrations and current composition guards","Preserve the restricted lint diagnostic on failure","Native Control Desk, voice, permission and module regressions","Preserve the restricted core diagnostic on failure","Actual PostgreSQL contention and audio receipt regressions","Preserve the restricted concurrency diagnostic on failure","Published Meet, Cultura, Bemtevi, surveys and internal module integration","Preserve the restricted main diagnostic on failure","Vue for Control Desk and the concurrent public module changes","Preserve the restricted vue diagnostic on failure","Check public regression inventory and keep the protected test gate pending","Preserve current synthetic diagnostics privately and verify recovery"]},"delta":{"run":50174007843,"sha":"2315785e29c038ae16b7c73af5a447c1904d6f8e","branch":"codex/control-desk-visual-validation-ci-20261217","job":"native_validation","phase":"native","source":"887b5eae8fa661bac8b25c3d1d5e30660ad3db9a","asset_id":898216070,"sha256":"e4ebc485c6db5ab3145e0fce6ee4ce4ee0a76bb2590e396c6dceb99b8c557193","bytes":644634,"required_steps":["Validate immutable infrastructure, scripts and capacity","Signed HTTPS Ubuntu dependencies in the disposable runner","Confirm effective host and process memory before regressions","Frozen public frontend dependencies","Own bounded audio tools for the existing native tests","Reload proven schema only into the four owned synthetic databases","Lint, original migrations and current composition guards","Preserve the restricted lint diagnostic on failure","Preserve audit records, validate revoked exports and recheck all 16 privacy cases","Preserve the restricted core diagnostic on failure","Vue for Control Desk and the concurrent public module changes","Preserve the restricted vue diagnostic on failure","Preserve current synthetic diagnostics privately and verify recovery"]},"native":{"run":50477759616,"sha":"aadcfa0d327698ae5aeaff8dbd9180f467bfa295","branch":"codex/control-desk-visual-five-ci-20261218","job":"isolated_lab2","phase":"native","source":"f4bbc75dd8647b509f9e596de409662881a9a3b1","asset_id":905588615,"sha256":"8e9f79d6abc7c51d4955c8d6dbe1cb8367b037e76560f8749808652d20e0564c","bytes":170860,"required_steps":["Validate immutable infrastructure, scripts and capacity","Signed HTTPS Ubuntu dependencies in the disposable runner","Confirm effective host and process memory before regressions","Frozen public frontend dependencies","Own bounded audio tools for the existing native tests","Check original identities and independently exercise the public application","Preserve current synthetic diagnostics privately and verify recovery"]}}
SRC="f4bbc75dd8647b509f9e596de409662881a9a3b1"
BASE="5dea05d1962b5e4d0af927c519d014229a95a410"
MATRIX={'ROADMAP.md': '177abbde493f3d416653bb554dd9bca53d86ae6c164979cf8e2d00c26f2f4c10', 'TASKS.md': 'e80983d51ab50852f4bd6fa86bf245f1665585a876d62fddf841f261f24339c7', 'app/controllers/api/v1/accounts/base_controller.rb': 'ec974a3d6427fa527085689661d729e3b6a176a88a95ca9a2cc39670f04ddb5c', 'app/controllers/api/v1/accounts/jrc_contact_center/access_authorizations_controller.rb': 'c2ef0338c979c82d0b8f05ea6d52a48dddaffc84bb9bfcc017a90068442e2e9c', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb': '67fecb598b63c4006f42da2e9b9284151e0b65335e9b823cbff71b27e4d223a9', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue': '2bd93741113aad91a90a4eaed108f335cda88557ff9015806ea8294353cf56b4', 'app/javascript/dashboard/helper/agentModuleAccess.js': '1138d5a97dddd1d6eebd181093d639118c09534289ba7eef2bde0521ca287697', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': '222f85a3e2cea25c800afe384e8d202254db464430fd6d7027622e71df7d8314', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js': '15d042f6ba386cff6987761c9804c8c47ee47c2a4bab5a514a26853dcd66f16b', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.vue': 'fca722e8bc3b336bd2aa6304568f43b40b644bb142a5940fea9641b6e0c9215e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AgentModuleMatrix.vue': '0ab5c4b367c58c9db51434c33803dd8978e5d2d6a81f68ab77056321597947f5', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.spec.js': '31fa032d64948a6b7c70d6ba75a1a0d2f113f657f97c564c34e9e6b2a52b50d7', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AuthorityAssignments.vue': '1c9484ff3f3b23e5b7da28335eb6036ed2a10f6222f04cfd9ac3cdde4e045048', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRolePermissions.vue': 'f82df805a56c1ac814a32ec687078a2be5fd860651082d653071acf2bbafb06e', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue': 'ed8dbc07634e082d1ce6b39d9a73e8a6ea0b29bfaa1e7092b7333f12f8fb4e6b', 'app/javascript/dashboard/routes/index.js': '13c370b8cbffa34b3f91e50226aa7fbdfec318f4c68bac1a88c7995fe4270de0', 'app/models/account_user.rb': 'ca0b783b11dd44e5954e01b6fcae2389488dae0bc0768223e13ef6d09b78de07', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb': 'aeaa3c23b73a04a3ec262480c0036c7c64da7a3837107bbd8c850fabfa11c127', 'app/policies/contact_policy.rb': 'b8c0b135b9094536160b82125b216e7c147aac6855b04278bf2994f1934fa53e', 'app/policies/jrc_contact_center/module_policy.rb': '2fd3d7a33fdc11ce3c965d917c12e944a4bbb394aaa50f7cdec13b2f8a081fcf', 'app/policies/jrc_customers/directory_policy.rb': '4f59cfaffb848101ee373424d60c5dd5d264bbd58477d1d32573709d0484facd', 'app/policies/jrc_relationship/module_policy.rb': 'bdb9aada00bf29971681c2f41a0f53a49c34c3e5ef8dd2f8047c6646c0614f2e', 'app/services/conversations/inbox_visibility.rb': '57d91830dfa9f56802e00394e7268d102e781ad7e18a7dc63d0df014829c62df', 'app/services/jrc_approvals/authorization.rb': 'aec899a862338862f272a4e576f30935360129fff6882a5e7ed82d36ce79aa98', 'app/services/jrc_contact_center/access_authorization.rb': '8472ec2d99cb6f99f1faafe66ed23855ca58115e6a5b2a29b18c4715ce030fd7', 'app/services/jrc_contact_center/administration.rb': '0fd250c8fe1eb21f99eefe08352cddc2a5fcb6c349e7499e075af5c16792c9c8', 'app/services/jrc_contact_center/desk_directory.rb': '69f579b80c8acc75951c1fd36a302759c184c7830a135972b997ae6c90e0e79a', 'app/services/jrc_contact_center/ivr_draft_access.rb': '2bd2e9ac8d205a17bab92e28dbbb365d8c3929f041bfbb4cacb0481397b9f1d5', 'app/services/jrc_contact_center/module_access.rb': 'a827ac4fbe71e8d7abd7bb9fee25b7c7c3a0ae81942cf7fbdd1bf7b50c29b0e2', 'app/services/jrc_operations/access.rb': 'c6f5d454aab2855a20b27a830fe1b37c676953ca2937b7720659ec87d3202c2f', 'app/services/jrc_operator/access.rb': 'e9ac348687da73d38a72e74ab94c9f38a7061f5400175bf8deac47875108b82e', 'app/services/jrc_projects/authorization.rb': 'b5bbb4dffe24b40bc09483b100df61724345edea0479b068e2361c872d67d52a', 'app/services/jrc_service_desk/operational_context.rb': '4a0383ae50a1519fcec67be378a688def1c56c3b863de71435c864ee0fb1e3d9', 'app/services/pabx/access.rb': 'f29e506c9970ca3ce9ff824910c55a5a1dc8796653cdcd1617d32246b06f6a30', 'app/services/search_service.rb': '4d9d56fa28e2a504e36a689bd607fef9e0e852ce07244c7eea8a6288db8b247f', 'app/views/api/v1/models/_user.json.jbuilder': 'd42ee4fffe85649469d2ed5cf257b081e53ccbf6846682614dac91db7b157778', 'db/migrate/20261219090000_add_jrc_module_limits_to_account_users.rb': 'a8a86cd2f12c72134801d48594392ac135b60a28627cda66b036f3dad32b6493', 'db/schema.rb': '3498580417f8f87ecdf16af5e498558ea4f4e970ad5031674131ded1f4b28c00', 'docs/adr/20261219-control-desk-consulta-administrativa.md': 'ea68191af3b7da3312d7e3a1ed356898896e2122d7ac77d21c6ab1b5966d442c', 'docs/adr/20261219-control-desk-matriz-de-acesso.md': '01053eab73005489a8b8fb598711b1d192c5a949e6259de4ba1f42680c66944a', 'spec/requests/api/v1/accounts/jrc_contact_center/agent_module_access_spec.rb': '9d869af0c40f00642d99eacbce40651d66cc6f298ee45e039f02244d51a83710', 'spec/requests/api/v1/accounts/jrc_contact_center/desk_read_spec.rb': 'b3478b453c9c9347dcad75f358a74e6c00f364dd30698dc27e7232ee6ad5c9a6'}
PRIOR="9bda3acb50a25ced057ef87a7016ceb354dc55d0"
REVIEWED={'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue': '61f8251b4eb803c1496e27d22effeab3e3501edefd6fe8341d745ab1aebc5673', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js': 'f287e9a86610bda585e9a222534f68bf279c52bdada45fb5d7f007745a3d515d', 'docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md': '9a3a383e648277934c8384f7f831e81bc3acb233eaa70d9907d90148abd0dc9c', 'TASKS.md': '4d3f0459490c4d0ce4c21c07e25b1db76cd22c08ea393b0e29fa6c89b59b33cf', 'ROADMAP.md': 'f6d9625f356830586a1fdcdddfec119cd7973ae41c1f4689d001b2a79d9ae03d', 'app/policies/jrc_contact_center/module_policy.rb': 'c3dd29148f54519cc47116840d6f1d85454ab3e55611358b976b6f77748e1c6b', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb': '314e340da5c046cf7ba7ca606d737209ad5d55347931b8fdc62a0a90dd892b8d', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb': 'fbc8f694d2d8a38070093cb0aab9c984895743a7261a81dfbb6d6dcda075136e', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue': '352e8146231e14dd94051a62da84a304b3166b57911e3c2fbeffda8450c66033', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/routes.js': 'f01d11098cec270c5be87b9006548cc6e86aa6dbfed92a9eab62dad0a9e05684', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue': 'fec242a72075083a7ed3865e14aad0fbd60c4f0ffd5c83df06c67a6efb516f84', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json': '32c792b139ae2a8baec45cda93f4976c7cfa624b53181b9faabcea238d907b6f', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/navigationPermissions.spec.js': '822113aff415f779a9ff4c6b44ca8ed8e11e0776c0e4d95e78c4bf654e65b244', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/layout.spec.js': '8747202d0df9663b06d000138efd5706dff89c2ea2fa85ec2a95fd3440b13ad0', 'docs/adr/20261218-control-desk-navegacao-administrativa.md': '80b246cd0d06a1e9dea96b8de217cb6520e5ade8b6358c407d9fcadce8249b9d'}
PARENT="397484633661032550b5b30e5092f9a0a41fc9f4"
SCHEMA="13b4cb950176192d0c07ee430d07aa907651a604"
CHANGES=["app/controllers/api/v1/accounts/call_history_controller.rb","app/controllers/api/v1/accounts/jrc_contact_center/supervisor_controller.rb","app/javascript/dashboard/i18n/locale/pt_BR/index.js","app/javascript/dashboard/routes/dashboard/crm/views/settings/OrganizationalStructureSettings.vue","app/javascript/dashboard/routes/dashboard/inbox/InboxVoicePanel.spec.js","app/javascript/dashboard/routes/dashboard/jrcAI/specs/JrcAiSettingsPage.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/AdministrationSection.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeTeamEditors.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/interface.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/PabxNativePage.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/visual/CallExperiencePage.spec.js","app/javascript/dashboard/routes/dashboard/videoConference/JrcMeetRooms.spec.js","script/jrc_call_center_e2e_seed.rb","spec/requests/api/v1/accounts/jrc_contact_center/extensions_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/native_main_privacy_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/quality_reviews_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_customer_links_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_internal_shares_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_report_exports_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recordings_spec.rb","spec/requests/api/v1/accounts/pabx_spec.rb","spec/services/jrc_contact_center/recording_customer_link_audit_spec.rb","spec/services/jrc_relationship/automatic_service_desk_surveys_spec.rb","spec/support/contact_center_ending_nico.rb","spec/support/contact_center_quality_review.rb","spec/support/contact_center_recording_archives.rb","tests/playwright/tests/e2e/ui/call-center-pabx-readiness-native.mjs","tests/playwright/tests/e2e/ui/call-center-pause-approval-native.mjs","tests/playwright/tests/e2e/ui/call-center-speech-provider-native.mjs"]
PLAN={"core_rspec":["spec/enterprise/controllers/api/v1/accounts/custom_roles_controller_spec.rb","spec/services/jrc_contact_center/facts_projector_spec.rb","spec/services/jrc_contact_center","spec/models/jrc_contact_center","spec/requests/api/v1/accounts/jrc_contact_center","spec/jobs/jrc_contact_center","spec/models/jrc_crm/activity_spec.rb","spec/services/pabx","spec/requests/api/v1/accounts/pabx_spec.rb","spec/requests/api/v1/accounts/pabx_security_spec.rb","spec/requests/api/v1/accounts/pabx_history_spec.rb","spec/requests/api/v1/accounts/pabx_recordings_spec.rb","spec/requests/api/v1/accounts/pabx_diagnostics_spec.rb","spec/requests/api/v1/accounts/call_history_spec.rb","spec/services/jrc_voice_quality","spec/controllers/api/v1/accounts/teams_controller_spec.rb","spec/controllers/api/v1/accounts/team_members_controller_spec.rb","spec/controllers/api/v1/accounts/agents_controller_spec.rb","spec/enterprise/controllers/api/v1/accounts/agents_controller_spec.rb","spec/enterprise/models/custom_role_spec.rb","spec/enterprise/models/contact_center_custom_role_audit_spec.rb","spec/enterprise/controllers/api/v1/accounts/audit_logs_controller_spec.rb","spec/services/jrc_crm/corporate_coverage_spec.rb","spec/models/jrc_crm/organizational_structure_spec.rb","spec/services/jrc_crm/current_structure_scopes_spec.rb","spec/services/jrc_crm/team_membership_projection_spec.rb","spec/requests/api/v1/accounts/crm/corporate_company_scope_spec.rb","spec/services/jrc_operator/commands_spec.rb","spec/services/jrc_customers/timeline_spec.rb","spec/serializers/jrc_approvals/request_serializer_pause_spec.rb","--exclude-pattern","**/recording_archive_concurrency_spec.rb,**/recording_relationship_concurrency_spec.rb,**/recording_quality_report_concurrency_spec.rb,**/recording_ticket_filter_concurrency_spec.rb,**/recording_customer_link_concurrency_spec.rb,**/recording_ticket_intake_concurrency_spec.rb,**/quality_review_persistence_failure_spec.rb,**/recording_task_concurrency_spec.rb,**/quality_review_concurrency_spec.rb,**/ending_service_desk_public_pipeline_spec.rb,**/ending_completion_projection_commit_spec.rb,**/ending_destination_commands_spec.rb,**/ending_manual_destination_intent_spec.rb,**/ending_selected_destination_retry_spec.rb,**/ending_typed_history_spec.rb,**/initial_destination_attempts_spec.rb,**/queue_destination_attempt_spec.rb,**/ending_typed_delivery_transaction_spec.rb,**/ending_typed_actual_broker_concurrency_spec.rb,**/ending_typed_mixed_destinations_spec.rb,**/recording_protocol_automation_spec.rb,**/ending_typed_execution_concurrency_spec.rb,**/synthetic_typed_destination_upgrade_spec.rb,**/ending_native_sd_update_concurrency_spec.rb,**/ending_native_crm_activity_concurrency_spec.rb,**/ending_native_service_desk_concurrency_spec.rb,**/ending_native_nico_queue_transaction_spec.rb,**/synthetic_nico_dispatch_upgrade_spec.rb,**/ending_native_crm_concurrency_spec.rb,**/ending_pending_project_run_spec.rb,**/ending_pending_run_concurrency_spec.rb,**/ending_actual_broker_concurrency_spec.rb,**/ending_attempt_history_spec.rb,**/ending_attempt_history_concurrency_spec.rb,**/ending_dispatch_native_spec.rb,**/synthetic_ending_attempt_upgrade_spec.rb,**/ending_attempt_execution_concurrency_spec.rb,**/synthetic_ending_execution_upgrade_spec.rb,**/ending_project_executor_concurrency_spec.rb,**/synthetic_ending_readiness_upgrade_spec.rb,**/ending_readiness_concurrency_spec.rb,**/ending_original_actor_concurrency_spec.rb,**/ending_execution_transaction_concurrency_spec.rb,**/ending_action_version_concurrency_spec.rb,**/ending_scope_concurrency_spec.rb,**/ending_confirmation_concurrency_spec.rb,**/sync_concurrency_spec.rb,**/native_role_concurrency_spec.rb,**/native_configuration_concurrency_spec.rb,**/ivr_draft_concurrency_spec.rb,**/acw_form_concurrency_spec.rb,**/qualification_form_concurrency_spec.rb,**/deferred_pause_concurrency_spec.rb,**/pause_approval_concurrency_spec.rb,**/native_team_scope_concurrency_spec.rb,**/native_operating_origins_spec.rb,**/audio_upload_concurrency_spec.rb,**/audio_inspection_concurrency_spec.rb,**/team_supervision_concurrency_spec.rb,**/ending_notification_delivery_spec.rb,**/ending_notification_actual_broker_spec.rb,**/ending_notification_concurrency_spec.rb,**/ending_notification_inbox_spec.rb,**/ending_notification_recovery_spec.rb,**/synthetic_ending_notification_upgrade_spec.rb,**/execute_native_notification_spec.rb,**/native_notification_recipient_spec.rb,**/rule_definition_notification_option_spec.rb,**/configuration_review_concurrency_spec.rb,**/recording_policy_sets_spec.rb,**/ivr_local_restorations_spec.rb","--format","progress","--format","json","--out","/tmp/call-center-rspec.json"],"core_vue":["app/javascript/dashboard/api/specs/jrcAiSpeechIdentity.spec.js","app/javascript/dashboard/routes/dashboard/jrcAI/specs/JrcAiSettingsPage.spec.js","app/javascript/dashboard/routes/dashboard/jrcAI/ProviderSpeechConfiguration.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter","app/javascript/dashboard/routes/dashboard/approvals","app/javascript/dashboard/routes/dashboard/jrcCustomers/components/ContactDetailsDialog.spec.js","app/javascript/dashboard/routes/dashboard/jrcCustomers/components/MasterContactDetails.spec.js","app/javascript/dashboard/routes/dashboard/jrcCustomers/components/Contact360Panel.spec.js","app/javascript/dashboard/routes/dashboard/webphone","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRoleEditor.spec.js","app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/NativeRoleRevision.spec.js","app/javascript/dashboard/store/modules/specs/customRole/actions.spec.js","app/javascript/dashboard/store/modules/specs/customRole/getters.spec.js","app/javascript/dashboard/store/modules/specs/customRole/mutations.spec.js","app/javascript/dashboard/components/widgets/BackButton.spec.js","app/javascript/dashboard/helper/specs/routeHelpers.spec.js","app/javascript/dashboard/helper/specs/permissionsHelper.spec.js","app/javascript/dashboard/api/specs/teams.spec.js","app/javascript/dashboard/store/modules/specs/teamMembers","app/javascript/dashboard/store/modules/specs/teams","app/javascript/dashboard/api/specs/jrcContactCenterRecordingExport.spec.js","app/javascript/dashboard/api/specs/jrcContactCenterHistoryContract.spec.js","app/javascript/dashboard/api/specs/nativeCallSourceIdentity.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useEndingDestinationHistory.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useEndingDestinationRequests.spec.js","app/javascript/dashboard/routes/dashboard/inbox/usePendingEndingRun.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useEndingAttemptHistory.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useEndingReasonConfirmation.spec.js","app/javascript/dashboard/routes/dashboard/inbox/EndingReasonConfirmation.spec.js","app/javascript/dashboard/routes/dashboard/inbox/PendingQualificationReasons.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useAttendanceClosing.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useQualificationForms.spec.js","app/javascript/dashboard/routes/dashboard/inbox/useQualificationDraftForms.spec.js","app/javascript/dashboard/routes/dashboard/inbox/HoyaInboxWorkspace.spec.js","app/javascript/dashboard/routes/dashboard/inbox/InboxVoicePanel.spec.js","--maxWorkers=1","--minWorkers=1","--no-file-parallelism","app/javascript/dashboard/routes/dashboard/serviceDesk/composables/useRecordingTicketContext.spec.js","app/javascript/dashboard/routes/dashboard/serviceDesk/helpers/recordingTicketSource.spec.js","app/javascript/dashboard/routes/dashboard/serviceDesk/views/spec/RecordingTicketForm.spec.js","app/javascript/dashboard/api/specs/serviceDeskOperationsRecording.spec.js","app/javascript/dashboard/routes/dashboard/jrcRelationship/RelationshipActivityForm.spec.js","--reporter=default","--reporter=json","--outputFile=/tmp/call-center-vitest.json"],"concurrency_rspec":["spec/requests/api/v1/accounts/jrc_contact_center/quality_review_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_task_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_quality_report_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/audio_upload_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/audio_inspection_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/configuration_review_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_archive_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/quality_review_persistence_failure_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_policy_sets_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/ivr_local_restorations_spec.rb"],"main_rspec":["spec/requests/api/v1/accounts/jrc_ai/speech_configurations_spec.rb","spec/requests/api/v1/accounts/jrc_ai/speech_configuration_concurrency_spec.rb","spec/services/jrc_ai/account_provider_spec.rb","spec/services/jrc_relationship/automatic_service_desk_surveys_spec.rb","spec/services/jrc_relationship/automatic_service_desk_surveys_concurrency_spec.rb","spec/requests/api/v1/accounts/jrc_meetings_spec.rb","spec/requests/api/v1/accounts/bemtevi_overview_spec.rb","spec/requests/super_admin/bemtevi_integrations_spec.rb","spec/services/jrc_bemtevi/client_spec.rb","spec/services/jrc_bemtevi/synchronization_spec.rb","spec/services/jrc_customers/bemtevi_import_spec.rb","spec/requests/jrc_culture/account_scope_spec.rb","spec/requests/jrc_culture/portal_spec.rb"],"corporate_rspec":["spec/services/jrc_approvals/core_spec.rb","spec/services/jrc_backoffice/authority_proposals_spec.rb","spec/services/jrc_backoffice/signer_rosters_spec.rb"],"additional_vue":["app/javascript/dashboard/routes/dashboard/videoConference/JrcMeetRooms.spec.js","app/javascript/dashboard/routes/dashboard/jrcCustomers/components/BemteviOverview.spec.js","app/javascript/dashboard/routes/dashboard/crm/helpers/spec/creationFlows.spec.js","app/javascript/dashboard/routes/dashboard/crm/views/leads/spec/LeadsIndex.spec.js","app/javascript/dashboard/routes/dashboard/crm/views/leads/spec/LeadHistoryNavigation.spec.js","app/javascript/dashboard/routes/dashboard/crm/views/settings/corporateFields.spec.js","app/javascript/dashboard/routes/dashboard/jrcCustomers","app/javascript/dashboard/routes/dashboard/serviceDesk/views/spec/MasterCustomerForm.spec.js","--maxWorkers=1","--minWorkers=1","--no-file-parallelism"],"merged_ruby":["app/controllers/api/v1/accounts/call_history_controller.rb","app/controllers/api/v1/accounts/jrc_ai/providers_controller.rb","app/services/jrc_relationship/automatic_service_desk_survey.rb","app/services/jrc_service_desk/automatic_survey_settings.rb","config/initializers/filter_parameter_logging.rb","app/controllers/concerns/call_history_recordings.rb","app/controllers/api/v1/accounts/jrc_contact_center/pabx_monitor_controller.rb","app/controllers/api/v1/accounts/jrc_contact_center/supervisor_controller.rb","app/services/jrc_contact_center/supervised_agents.rb","app/services/pabx/access.rb","spec/requests/api/v1/accounts/call_history_spec.rb","spec/requests/api/v1/accounts/jrc_ai/speech_configurations_spec.rb","spec/requests/api/v1/accounts/pabx_history_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/native_main_privacy_spec.rb","app/services/jrc_culture/receipt.rb"]}
TITLES=["native infrastructure nonroot cannot open infrastructure controls through a forced route","native authenticated navigation honors inherited supervision, denied reports and revocation","linked Customer Master preserves native permissions, persisted values and attendance drafts","linked Customer Master operating records remain visible in their native scope after real UI creation","team roster last eligible withdrawal uses real native review, persistence and scoped audit","Hoya workspace native restores and persists versioned ACW answers in the actual voice workspace","native account speech settings preserve explicit review, current identity and no provider generation","all-scope pause approval native requires both managers, preserves ACW and denies cross-unit decisions"]
PRODUCT=Path(os.environ['JRC_CC_PRODUCT_WORKSPACE'])
CONFIG=Path(os.environ["JRC_CC_INFRASTRUCTURE_WORKSPACE"])
PROJECTS=['desktop-light','desktop-dark','mobile-light','mobile-dark']
EXPECTED=['core-rspec','concurrency-rspec','main-integration-rspec','culture-concurrency-rspec','approvals-backoffice-rspec',
          'core-vitest','consolidated-vitest','ruby-lint','eslint','migration-guards','migration-source-identity','ownership-manifest','ownership-manifest-tests']

def proof(key):
    pin=PINS[key]
    run=pin["run"]
    assert run!=int(os.environ["GITHUB_RUN_ID"])
    historical=key=="public"
    state="failure" if historical else "success"
    r=api(API+"/actions/runs/"+str(run))
    assert r["id"]==run and r["conclusion"]==state and r["status"]=="completed" and r["run_attempt"]==1
    assert r["event"]=="workflow_dispatch" and r["path"]==".github/workflows/teste-runner.yml"
    assert r["head_sha"]==pin["sha"] and r["head_branch"]==pin["branch"]
    for repo in (r["repository"],r["head_repository"]):
        assert repo["id"]==1402004925 and repo["full_name"]==REPO
    jobs=api(API+"/actions/runs/"+str(run)+"/jobs?per_page=100")
    assert jobs["total_count"]==len(jobs["jobs"])==1
    job=jobs["jobs"][0]
    assert job['run_id']==run and job["head_sha"]==pin["sha"] and job['name']==pin["job"] and job["conclusion"]==state
    if historical:
        assert run==50163904530
        assert [[s["name"],s["conclusion"]] for s in job["steps"] if s["conclusion"]!="success"]==[["Native Control Desk, voice, permission and module regressions","failure"],["Vue for Control Desk and the concurrent public module changes","failure"],["Check public regression inventory and keep the protected test gate pending","skipped"],["Post Run actions/setup-node@49933ea5288caeca8642d1e84afbd3f7d6820020","skipped"]]
    else:
        assert job["steps"] and all(s["conclusion"]=="success" for s in job["steps"])
    for title in pin["required_steps"]:
        assert sum(s["name"]==title for s in job["steps"])==1
    draft=api(API+"/releases/"+str(RELEASE))
    assert draft["draft"] is True and draft["published_at"] is None
    denied(draft["url"])
    asset=next(a for a in draft["assets"] if a["id"]==pin["asset_id"])
    assert asset["url"]==API+"/releases/assets/"+str(pin["asset_id"])
    assert asset["name"]=="control-desk-"+pin["phase"]+"-"+str(run)+"-1.zip"
    assert asset["digest"]=="sha256:"+pin["sha256"] and asset["size"]==pin["bytes"] and 0<asset["size"]<=160*1024**2
    denied(asset["url"])
    denied(asset["browser_download_url"])
    raw=recover(asset,asset["size"])
    assert hashlib.sha256(raw).hexdigest()==pin["sha256"]
    z=zipfile.ZipFile(io.BytesIO(raw))
    assert len(z.namelist())==len(set(z.namelist())) and sum(i.file_size for i in z.infolist())<150*1024**2
    assert all(not stat.S_ISLNK(i.external_attr>>16) and i.file_size<=32*1024**2 for i in z.infolist())
    m=json.loads(z.read('MANIFEST.json'))
    assert m["run"]==run and m["attempt"]==1 and m["source_sha"]==pin["source"]
    assert m["synthetic_only"] is True and m["job_status"]==state and m["infrastructure_sha"]==pin["sha"] and m["phase"]==pin["phase"]
    assert set(m["files"])|{"MANIFEST.json"}==set(z.namelist()) 
    assert {f for f in m["files"] if f.startswith("failure")}==({"failure-core.json","failure-vue.json"} if historical else set())
    for name, row in m["files"].items():
        data=z.read(name)
        assert hashlib.sha256(data).hexdigest()==row["sha256"] and len(data)==row["bytes"]
    return lambda n: json.loads(z.read(n+".json"))

def main():
    assert os.environ['GITHUB_SHA']==os.environ["EXPECTED_INFRA_SHA"] and os.environ["SOURCE_SHA"]==SRC
    assert os.environ['GITHUB_REF_NAME']=="codex/control-desk-visual-image-ci-20261217"
    assert PINS["prepare"]["source"]==PARENT and PINS["native"]["source"]==PINS["browser"]["source"]==SRC
    assert subprocess.check_output(["git","rev-parse",SCHEMA+"^"],cwd=PRODUCT).decode().strip()==PARENT
    assert subprocess.check_output(["git","diff","--no-renames","--name-only",SCHEMA,PRIOR],cwd=PRODUCT).decode().splitlines()==CHANGES
    assert subprocess.check_output(["git","diff","--no-renames","--name-only",PRIOR,BASE],cwd=PRODUCT).decode().splitlines()==sorted(REVIEWED)
    assert subprocess.check_output(["git","diff","--no-renames","--name-only",SCHEMA,BASE],cwd=PRODUCT).decode().splitlines()==sorted(set(CHANGES+list(REVIEWED)))
    for name,digest in REVIEWED.items():
        assert hashlib.sha256(subprocess.check_output(["git","show",BASE+":"+name],cwd=PRODUCT)).hexdigest()==digest
    assert subprocess.check_output(["git","diff","--no-renames","--name-only",BASE,SRC],cwd=PRODUCT).decode().splitlines()==sorted(MATRIX)
    assert all(hashlib.sha256((PRODUCT/p).read_bytes()).hexdigest()==sha for p,sha in MATRIX.items())
    for ref in [BASE,SCHEMA,"02a7230c6ce5903d12386a7d98e19e9a7827eee6","0da15be236ba43fcfc01ec0f65877321bcf0a38d"]:
        subprocess.run(["git","merge-base","--is-ancestor",ref,SRC],check=True,cwd=PRODUCT)
    prep=proof("prepare")
    record=prep("preparation-proof")
    assert record["source_before"]==PARENT and record["final_source_sha"]==SCHEMA
    assert all(record[k] is True for k in ["all_passed","historical_Ruby_SQL_unchanged","idempotent","independent_schema_reload","native_enum_validation","columns_and_indexes_compared"])
    assert (record["fresh_migrations"],record["upgrade_migrations"],record["preserved_synthetic_rows"],record["native_privacy_examples"])==(53,30,4,16)
    verify_native(prep("native-privacy"),"native-privacy",16)
    paths=record["generated_product_files"]
    assert "db/schema.rb" in paths and set(paths)<={"db/schema.rb","config/jrc_flow_ownership_guards.json","deploy/jrc/MODULE-COMPOSITION-MANIFEST.json"}
    assert set(subprocess.check_output(["git","diff","--name-only",PARENT,SCHEMA],cwd=PRODUCT).decode().splitlines())==set(paths)
    for p,sha in paths.items():
        assert hashlib.sha256(subprocess.check_output(["git","show",BASE+":"+p],cwd=PRODUCT)).hexdigest()==sha
    # No failed aggregate is relabelled. The exact failed identities have separate, complete retests.
    public,delta,native=proof("public"),proof("delta"),proof("native")
    assert len(set(pin["run"] for pin in PINS.values()))==5
    def git(*args):
        return subprocess.check_output(["git",*args],cwd=PRODUCT).decode().strip()
    initial="68aeb59c591d54203742488e97d2d1743f5e2d46"
    current=['ROADMAP.md', 'TASKS.md', 'app/controllers/api/v1/accounts/jrc_contact_center/administration_controller.rb', 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue', 'app/javascript/dashboard/i18n/locale/en/jrcContactCenter.json', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/layout.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/navigationPermissions.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/routes.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue', 'app/models/concerns/jrc_contact_center/account_user_permissions.rb', 'app/policies/jrc_contact_center/module_policy.rb', 'docs/adr/20261218-control-desk-navegacao-administrativa.md']
    production="b433ac32f145f56575abd5f232d0f0c53bfcbff8"
    first="029628800ccb496d9eafcfc50cd766f3ff9550d5"
    assert git("rev-list","-n","1","--parents",BASE).split()==[BASE,first]
    assert git("rev-list","-n","1","--parents",first).split()==[first,production]
    assert git("diff","--no-renames","--name-only",first,BASE).splitlines()==["app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js"]
    assert git("diff","--no-renames","--name-only",production,BASE).splitlines()==current
    assert git("rev-list","-n","1","--parents",production).split()==[production,initial]
    assert git("rev-list","-n","1","--parents",initial).split()==[initial,PRIOR]
    assert git("diff","--no-renames","--name-only",initial,production).splitlines()==['app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.spec.js', 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue']
    cursor=PRIOR
    for changed in [["tests/playwright/tests/e2e/ui/call-center-pabx-readiness-native.mjs","tests/playwright/tests/e2e/ui/call-center-pause-approval-native.mjs","tests/playwright/tests/e2e/ui/call-center-speech-provider-native.mjs"],["spec/requests/api/v1/accounts/jrc_contact_center/recording_report_exports_spec.rb"],["spec/requests/api/v1/accounts/jrc_contact_center/recording_internal_shares_spec.rb","spec/requests/api/v1/accounts/jrc_contact_center/recording_report_exports_spec.rb"]]:
        assert len(git("rev-list","-n","1","--parents",cursor).split())==2
        assert git("diff","--no-renames","--name-only",cursor+"^",cursor).splitlines()==changed
        cursor=git("rev-parse",cursor+"^")
    assert cursor==PINS['public']['source'] and git("rev-parse",PRIOR+"^")==PINS['delta']['source']
    assert public("failure-core")["message"]=="core-rspec failed"
    assert public("failure-vue")["message"]=="Missing Vue path: app/javascript/dashboard/routes/dashboard/settings/customRoles"
    for receipt in (public,delta):
        assert all(receipt(n+"-exit")["exit"]==0 for n in EXPECTED[7:])
        assert not any(r['introduced'] for r in receipt("merged-ruby-style"))
        assert receipt("schema-syntax-exit")["exit"]==0 and receipt("ruby-lint")["summary"]["offense_count"]==0
        checks=receipt("rails-dumper-lint")["files"]
        assert len(checks)==1 and checks[0]["path"].removeprefix("./")=="db/schema.rb"
        if checks[0]["offenses"]:
            issue,=checks[0]["offenses"]
            assert issue["cop_name"]=="Lint/EmptyBlock" and issue["location"]["start_line"]==3089
        for db in ("jrc_sd_bc_portal_concurrency_20261025_test","corporate_gratuity_disposable","jrc_rel_v2_candidate_test","jrc_culture_test"):
            for verb in ("schema-load-","schema-idempotence-"):
                assert receipt(verb+db+"-exit")["exit"]==0
    assert public("core-rspec-exit")["exit"]==1 and delta("core-rspec-exit")["exit"]==0
    assert all(public(n+"-exit")["exit"]==0 for n in EXPECTED[1:6])
    assert all(delta(n+"-exit")["exit"]==0 for n in EXPECTED[5:7])
    def ids(rows):
        return hashlib.sha256("\n".join(sorted(r["id"] for r in rows)).encode()).hexdigest()
    src=public("core-rspec")
    old=src['examples']
    summary=src["summary"]
    assert len({r["id"] for r in old})==len(old)==summary["example_count"]==4342
    assert summary["pending_count"]==summary["errors_outside_of_examples_count"]==0 and summary["failure_count"]==2
    problems=[r for r in old if r["status"]!="passed"]
    assert sorted(r["id"].split("/")[-1] for r in problems)==["recording_internal_shares_spec.rb[1:11]","recording_report_exports_spec.rb[1:1]"]
    corrected=delta("core-rspec")
    verify_native(corrected,"focused",68)
    refreshed={r["id"]:r for r in corrected["examples"]}
    assert set(refreshed)<={r['id'] for r in old}
    affected={r['file_path'] for r in problems}
    assert all(r["id"] in refreshed for r in old if r['file_path'] in affected)
    assert all(r["full_description"]==refreshed[r["id"]]["full_description"] for r in old if r["id"] in refreshed)
    current=[refreshed.get(r['id'],r) for r in old]
    assert all(r['status']=='passed' and not r.get('exception') for r in current)
    assert sum(r['file_path'].endswith("native_main_privacy_spec.rb") for r in corrected["examples"])==16
    counts={'core-rspec':len(current)}
    for name,total in zip(EXPECTED[1:5],(65,119,1,85)):
        data=public(name)
        counts[name]=verify_native(data,name,total)
        current.extend(data['examples'])
    assert len(current)==len(set(e['id'] for e in current))==4612
    assert ids(current)=="1bd4129a8c06a6fcc40421a2267809249b215668bae7f67bd819f78922a188d7"
    all_vue=Counter()
    for receipt,name,total in [(public,'core-vitest',3180),(delta,'core-vitest',42),(delta,'consolidated-vitest',200)]:
        d=receipt(name)
        verify_vue(d,name,total)
        assert d['numTodoTests']==0
        rows=Counter((f["name"].split("/product/")[-1],c["fullName"]) for f in d["testResults"] for c in f["assertionResults"])
        previous=sum(all_vue.values())
        all_vue|=rows
        counts[name]=counts.get(name,0)+sum(all_vue.values())-previous
    assert sum(all_vue.values())==3377 and len({p for p,n in all_vue})==271
    for target in PLAN["core_vue"]+PLAN["additional_vue"]:
        if target.startswith("app/"):
            assert any(p==target or p.startswith(target+"/") for p,name in all_vue),target
    assert all(native(k+"-exit")["exit"]==0 for k in ("previous","upgrade","init","idempotent","figure11"))
    upgraded=native("upgrade-check")
    assert upgraded["source"]==SRC and upgraded["prior"]==BASE and upgraded["match"]
    assert upgraded["expected"]==upgraded["actual"]==MATRIX["db/schema.rb"]
    matrix=native("figure11")
    matrix_count=matrix["summary"]["example_count"]
    assert matrix_count>=10 and len(matrix["examples"])==matrix_count
    assert {Path(x["file_path"]).stem for x in matrix["examples"]}=={"agent_module_access_spec","desk_read_spec","access_authorizations_spec","administration_security_spec","recordings_spec","access_scope_spec"}
    assert matrix["summary"]["failure_count"]==matrix["summary"]["pending_count"]==matrix["summary"]["errors_outside_of_examples_count"]==0
    assert all(x["status"]=="passed" for x in matrix["examples"])
    isolation=native('isolated-summary')
    assert isolation['source_sha']==SRC and isolation['infrastructure_sha']==PINS["native"]["sha"]
    assert isolation['synthetic_only'] and isolation['no_private_identity'] and isolation['available_memory']>=8*1024**3
    assert isolation['original_passes']==0 and isolation['blocked_originals']==5 and isolation['independent_public_passes']==5
    restricted=native("restricted-status")
    assert restricted['restricted_repository']==2 and restricted['restricted_branch']==3 and restricted['unchanged']
    assert restricted['original_exit']==native('restricted-originals-exit')['exit']==1
    blocked=native('restricted-originals')
    assert blocked['summary']['failure_count']==5 and all(r['status']=="failed" for r in blocked['examples'])
    assert ids(blocked['examples'])==restricted["original_ids"]=="ada260f4ab0e237c89581b32257757847bb0e002ae4c6614b6ba577cf5fa05a3"
    assert all(native(k+"-exit")['exit']==0 for k in ('init','idempotent','capacity','public-service'))
    verify_native(native('public-service'),'lab2-services',5)
    browser=proof("browser")
    assert browser("cards-capacity")["availableMemory"]>=8*1024**3
    lint=browser("cards-lint")
    assert len(lint)==15 and all(row["errorCount"]==0 for row in lint)
    assert {Path(row["filePath"]).name for row in lint}==set(['AdministrationSection.spec.js', 'AdministrationSection.vue', 'AgentModuleMatrix.vue', 'AuthorityAssignments.spec.js', 'AuthorityAssignments.vue', 'ContactCenterLayout.vue', 'ControlDeskPage.spec.js', 'ControlDeskPage.vue', 'NativeRolePermissions.vue', 'Sidebar.vue', 'agentModuleAccess.js', 'index.js', 'layout.spec.js', 'navigationPermissions.spec.js', 'routes.js'])
    cards=browser("cards-vitest")
    assert cards["success"] and cards["numTotalTests"]==cards["numPassedTests"]>8 and cards["numTodoTests"]==0
    assert {Path(row["name"]).name for row in cards["testResults"]}=={"AuthorityAssignments.spec.js","ControlDeskPage.spec.js","AdministrationSection.spec.js","AdministrationPendingAlerts.spec.js","interface.spec.js","navigationPermissions.spec.js","layout.spec.js"}
    own,=[row for row in cards["testResults"] if row["name"].endswith("/ControlDeskPage.spec.js")]
    assert len(own["assertionResults"])==12 and all(c["status"]=="passed" for row in cards["testResults"] for c in row["assertionResults"])
    report=browser("browser-results")
    assert verify_chrome(report,dict(expected_Chrome=32,per_project=8,projects=PROJECTS))==32
    def cases(suite):
        for spec in suite.get("specs",[]):
            assert spec["file"].endswith("call-center-native.spec.ts")
            for test in spec["tests"]: yield (spec["title"],test["projectName"])
        for child in suite.get("suites",[]): yield from cases(child)
    assert set(cases(report))=={(title,project) for title in TITLES for project in PROJECTS}
    assert browser("browser-summary")==dict(passed=True,source_sha=SRC,projects=PROJECTS,cases=32)
    assert all(browser(n+"-exit")["exit"]==0 for n in ["frontend","load","idempotent","playwright","version","server","bootstrap","chrome"])
    output=dict(matrix_tests=matrix_count,upgraded_schema=upgraded["actual"],card_tests=cards["numPassedTests"],source_sha=SRC,blocked_originals=5,original_passes=0,independent_public_passes=5,
                prior_run=PINS["public"]["run"],retest_run=PINS["delta"]["run"],native_run=PINS["native"]["run"],artifact_sha256=PINS["native"]["sha256"],
                native_and_browser_evidence_verified=True,native_run_completed_successfully=True,preview_only=True,
                browser_run=PINS["browser"]["run"],browser_sha256=PINS["browser"]["sha256"],schema_run=PINS["prepare"]["run"],
                schema_sha256=PINS["prepare"]["sha256"],tests=counts,privacy_cases=16,browser_cases=32,all_gates=EXPECTED)
    path=Path(os.environ["RUNNER_TEMP"])/"jrc-visual-proof.json"
    with path.open("x") as out: json.dump(output,out,sort_keys=True)
    with open(os.environ["GITHUB_ENV"],"a") as env:
        env.write("JRC_CC_NATIVE_PROOF="+str(path)+"\nJRC_CC_NATIVE_PROOF_SHA256="+hashlib.sha256(path.read_bytes()).hexdigest()+"\n")
    print("Schema, native, Vue and browser receipts verified for approved preview source.")

if __name__=="__main__":
    try: main()
    except Exception as exc:
        import traceback
        print("Evidence check stopped",type(exc).__name__,[l.lineno for l in traceback.extract_tb(exc.__traceback__) if l.filename==__file__])
        sys.exit(1)
