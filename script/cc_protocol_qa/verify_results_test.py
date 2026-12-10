"""Hermetic negative tests of evidence requirements, without Rails/browser execution."""
from copy import deepcopy
import unittest
from unittest.mock import patch
import verify_results as subject

class EvidenceTests(unittest.TestCase):
    def test_exact_twelve_native_identity_collection(self):
        data = {'suites': [], 'specs': [{'title': title, 'tests': [{'projectName': name} for name in subject.PROJECTS]} for title in [subject.TITLE,subject.PAUSE_TITLE,subject.SPEECH_TITLE]]}
        self.assertEqual(subject.chrome(data, collection=True)['collected'], 12)
        for change in ['duplicate', 'missing', 'wrong-title', 'outside-error']:
            bad = deepcopy(data)
            if change == 'duplicate': bad['specs'][0]['tests'][0] = bad['specs'][0]['tests'][1]
            elif change == 'missing': bad['specs'][0]['tests'].pop()
            elif change == 'wrong-title': bad['specs'][0]['title'] = 'unrelated'
            else: bad['errors'] = ['error']
            with self.subTest(change=change), self.assertRaises(AssertionError):
                subject.chrome(bad, collection=True)


    def test_speech_receipt_requires_real_config_persistence_conflict_and_native_denial(self):
        good={'product_sha':'pinned','synthetic':True,'project':'mobile-dark','actual_dark_theme':True,
              'account_id':'123','provider_id':'456','agent_denied_status':401,'native_patch_statuses':[200,409,200],
              'page_errors':[],'prohibited_requests':[],'actual_provider_generation_executed':False,
              'external_homologation':False,'whole_synthesis_wizard_or_figure_accepted':False,
              'restricted_administrator_denied_status':401,'native_restricted_profile_route_denied':True,
              'screenshots':['reviewed.png','conflict.png','persisted.png','restricted.png']}
        flags=['current_account_and_native_administrator','explicit_model_and_review','persisted_and_reloaded',
               'concurrent_revision_refused','conflict_preserved_selection','reload_requires_new_review',
               'chat_settings_and_default_preserved','no_credential_configured','native_restricted_profile_route_denied']
        good.update({key:True for key in flags})
        with patch.object(subject,'Path') as path:
            path.return_value.is_file.return_value=True
            self.assertTrue(subject.speech_configuration(good,'pinned'))
            for key,value in [(key,False) for key in flags]+[
                ('product_sha','wrong'),('actual_dark_theme',False),('account_id','other'),('provider_id','0'),
                ('restricted_administrator_denied_status',200),('agent_denied_status',200),('native_patch_statuses',[200,200,200]),('page_errors',['error']),
                ('prohibited_requests',['external']),('actual_provider_generation_executed',True),
                ('external_homologation',True),('whole_synthesis_wizard_or_figure_accepted',True),
                ('screenshots',['duplicate.png']*4)]:
                bad=deepcopy(good);bad[key]=value
                with self.subTest(key=key,value=value),self.assertRaises(AssertionError):
                    subject.speech_configuration(bad,'pinned')
            path.return_value.is_file.return_value=False
            with self.assertRaises(AssertionError):subject.speech_configuration(good,'pinned')

    def test_old_eight_case_collection_cannot_approve_the_new_twelve_case_increment(self):
        data={'specs':[{'title':title,'tests':[{'projectName':name} for name in subject.PROJECTS]}
                       for title in [subject.TITLE,subject.PAUSE_TITLE]]}
        with self.assertRaises(AssertionError):subject.chrome(data,collection=True)

    def test_missing_or_failed_rspec_cannot_be_success(self):
        for count in [0, 1, 100]:
            data = {'summary': {'example_count': count}, 'examples': []}
            with self.subTest(count=count), self.assertRaises(AssertionError):
                subject.rails(data, {'examples': []})

    def test_vue_requires_all_158_examples_and_native_file_identities(self):
        counts = {'RecordingTranscript.spec.js': 39, 'RecordingAnalysis.spec.js': 20,
                  'RecordingDetailsDialog.spec.js': 28, 'ScopedNativeRecordingPlayer.spec.js': 23, 'PauseCatalogEditor.spec.js': 21,
                  'ProviderSpeechConfiguration.spec.js': 13, 'JrcAiSettingsPage.spec.js': 10, 'jrcAiSpeechIdentity.spec.js': 4}
        data = {'numTotalTests': 158, 'numPassedTests': 158, 'numFailedTests': 0, 'numPendingTests': 0,
                'testResults': [{'name': name, 'status': 'passed', 'assertionResults': [{'status': 'passed'}] * count}
                                for name, count in counts.items()]}
        self.assertEqual(subject.vue(data)['examples'], 158)
        old = deepcopy(data)
        old['testResults'] = old['testResults'][:5]
        old['numTotalTests'] = old['numPassedTests'] = 131
        with self.assertRaises(AssertionError): subject.vue(old)
        for count in [0, 131, 157, 159]:
            bad = deepcopy(data)
            bad['numTotalTests'] = bad['numPassedTests'] = count
            with self.subTest(stale_or_wrong_count=count), self.assertRaises(AssertionError): subject.vue(bad)
        for kind in ['duplicate', 'missing', 'wrong-new-file', 'failed-new-case']:
            bad = deepcopy(data)
            if kind == 'duplicate': bad['testResults'][-1] = deepcopy(bad['testResults'][-2])
            elif kind == 'missing': bad['testResults'].pop()
            elif kind == 'wrong-new-file': bad['testResults'][-1]['name'] = 'unrelated.spec.js'
            else: bad['testResults'][-1]['assertionResults'][0] = {'status': 'failed'}
            with self.subTest(case=kind), self.assertRaises(AssertionError): subject.vue(bad)
        for field in ['numFailedTests', 'numPendingTests']:
            bad = deepcopy(data); bad[field] = 1
            with self.subTest(field=field), self.assertRaises(AssertionError): subject.vue(bad)
        bad = deepcopy(data); bad['testResults'][0]['name'] = 'unrelated.spec.js'
        with self.assertRaises(AssertionError): subject.vue(bad)


    def test_native_controls_reject_missing_fake_or_unpaused_measurements(self):
        good={'skip_seconds':15,'skipped_positions':[15,0,0,90],'skip_preserved_paused_state':True,'playback_rate':1.5,'volume':0.4,'played_seconds':0.2,'paused_after_click':True,
              'native_audit_status':200,'native_audit_logged':True,'native_audit_request_id':'019c0000-0000-4000-8000-000000000001'}
        self.assertTrue(subject.native_controls(good))
        for key,value in [('skip_seconds',1),('skipped_positions',[15,0,0,100]),('skip_preserved_paused_state',False),('playback_rate',1),('volume',1),('played_seconds',0),('played_seconds',90),('paused_after_click',False),('native_audit_status',403),('native_audit_logged',False),('native_audit_request_id','invalid')]:
            bad=deepcopy(good);bad[key]=value
            with self.subTest(key=key,value=value),self.assertRaises(AssertionError): subject.native_controls(bad)
        with self.assertRaises(KeyError): subject.native_controls({})

    def test_requires_three_real_distinct_postgresql_session_observations(self):
        rows=[]
        for data in [{'rejected_duplicates':2},{'independent_scope':'account','completed':True},
                     {'independent_scope':'call','completed':True}]:
            rows.append({'synthetic':True,'external_provider_execution':False,'source_sha':'pinned',
                         'database':'jrc_sd_bc_portal_concurrency_20261025_test',
                         'observed_native_sessions':[{'owner_backend_pid':101,'contender_backend_pid':102,**data}]})
        self.assertEqual(subject.nico_sessions(rows,'pinned')['actual_PostgreSQL_probes'],3)
        for kind in ['missing','same-session','wrong-source','duplicate-scope','provider-executed']:
            bad=deepcopy(rows)
            if kind=='missing':bad.pop()
            elif kind=='same-session':bad[0]['observed_native_sessions'][0]['contender_backend_pid']=101
            elif kind=='wrong-source':bad[0]['source_sha']='unapproved'
            elif kind=='duplicate-scope':bad[2]['observed_native_sessions'][0]['independent_scope']='account'
            else:bad[0]['external_provider_execution']=True
            with self.subTest(case=kind),self.assertRaises(AssertionError):
                subject.nico_sessions(bad,'pinned')


    def test_reviewed_provider_changes_require_two_real_mutex_observations(self):
        rows=[{'source_sha':'pinned','synthetic':True,'external_provider_execution':False,
               'database':'jrc_sd_bc_portal_concurrency_20261025_test','action':action,'http_status':status,
               'observed_native_sessions':[{'owner_backend_pid':101,'contender_backend_pid':102,
                                           'actual_account_mutex_wait':True}]}
              for action,status in [('generic',200),('revocation',401)]]
        self.assertEqual(subject.provider_sessions(rows,'pinned')['actual_PostgreSQL_provider_probes'],2)
        for kind in ['missing','same-session','not-observed','wrong-source','wrong-status','duplicate','external']:
            bad=deepcopy(rows)
            if kind=='missing':bad.pop()
            elif kind=='same-session':bad[0]['observed_native_sessions'][0]['contender_backend_pid']=101
            elif kind=='not-observed':bad[0]['observed_native_sessions'][0]['actual_account_mutex_wait']=False
            elif kind=='wrong-source':bad[0]['source_sha']='wrong'
            elif kind=='wrong-status':bad[1]['http_status']=200
            elif kind=='duplicate':bad[1]['action']='generic'
            else:bad[0]['external_provider_execution']=True
            with self.subTest(kind=kind),self.assertRaises(AssertionError):
                subject.provider_sessions(bad,'pinned')


if __name__ == '__main__':
    unittest.main()
