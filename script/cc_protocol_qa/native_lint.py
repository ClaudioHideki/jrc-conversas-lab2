"""Native cops on exact changed sources, compared with the immutable approved base; no exclusions or configuration changes."""
from pathlib import Path
import hashlib,json,os,runpy,subprocess
root=Path(os.environ['JRC_QA_PRODUCT']);base='3c25e85dbfcf5f9647621e4d3efae7dc0ec8ecf6'
# Reuse the complete immutable HEAD/tree/manifest check before any native command.
runpy.run_path(str(Path(os.environ['JRC_QA_INFRASTRUCTURE'])/'script/cc_protocol_qa/validate_product.py'))
os.chdir(root)
for p in root.glob('.rubocop*.yml'):
    assert p.read_text()==subprocess.check_output(['git','show',base+':'+p.name],text=True)
module=runpy.run_path(str(root/'script/jrc_call_center_lint.py'))
assert (root/'script/jrc_call_center_lint.py').read_text()==subprocess.check_output(['git','show',base+':script/jrc_call_center_lint.py'],text=True)
paths=['spec/requests/api/v1/accounts/jrc_ai/speech_configuration_concurrency_spec.rb', 'script/jrc_call_center_pause_seed.rb', 'app/services/jrc_ai/speech_synthesis/provider_settings.rb', 'app/controllers/api/v1/accounts/jrc_ai/providers_controller.rb', 'spec/requests/api/v1/accounts/jrc_ai/speech_configurations_spec.rb', 'app/services/jrc_contact_center/nico_recording_source.rb', 'app/services/jrc_contact_center/nico_recording_processor.rb', 'spec/services/jrc_contact_center/nico_recording_source_spec.rb', 'spec/services/jrc_contact_center/nico_recording_processor_spec.rb', 'spec/support/contact_center_native_voice_analysis.rb', 'app/services/jrc_ai/speech_synthesis/error.rb', 'app/services/jrc_ai/speech_synthesis/configuration.rb', 'app/services/jrc_ai/speech_synthesis/request.rb', 'app/services/jrc_contact_center/audio_synthesis_client.rb', 'spec/services/jrc_ai/speech_synthesis/configuration_spec.rb', 'spec/services/jrc_ai/speech_synthesis/request_spec.rb', 'spec/services/jrc_contact_center/audio_synthesis_client_spec.rb', 'app/services/jrc_voice_quality/supabase_client.rb', 'spec/services/jrc_voice_quality/supabase_client_scope_spec.rb', 'app/services/jrc_voice_quality/call_processing_lock.rb', 'spec/services/jrc_voice_quality/call_processing_lock_spec.rb', 'app/controllers/api/v1/accounts/call_quality_analyses_controller.rb', 'app/controllers/api/v1/accounts/jrc_contact_center/quality_reviews_controller.rb', 'app/services/jrc_contact_center/pause_reason_definition.rb', 'app/services/jrc_voice_quality/openai_client.rb', 'app/services/jrc_voice_quality/processor.rb', 'app/services/jrc_voice_quality/segment_sentiment.rb', 'app/services/jrc_voice_quality/transcription_timing.rb', 'script/jrc_call_center_e2e_seed.rb', 'spec/integration/jrc_contact_center/owned_quality_source.rb', 'spec/requests/api/v1/accounts/jrc_contact_center/pause_catalog_spec.rb', 'spec/requests/api/v1/accounts/jrc_contact_center/recording_transcripts_spec.rb', 'spec/services/jrc_contact_center/pause_catalog_spec.rb', 'spec/services/jrc_contact_center/synthetic_recorded_call_quality_spec.rb', 'spec/services/jrc_voice_quality/openai_client_spec.rb', 'spec/services/jrc_voice_quality/processor_spec.rb', 'spec/services/jrc_voice_quality/segment_sentiment_spec.rb', 'spec/services/jrc_voice_quality/transcription_timing_spec.rb']
rows=[]
for path in paths:
    subprocess.run(['ruby','-c',path],check=True)
    prior=subprocess.run(['git','show',base+':'+path],capture_output=True,text=True);assert prior.returncode in (0,128)
    before=prior.stdout if prior.returncode==0 else '';current=(root/path).read_text()
    reports=[]
    for source in [before,current]:
        command=subprocess.run(['bundle','exec','rubocop','--stdin',path,'--format','json'],input=source,text=True,capture_output=True)
        assert command.returncode in [0,1],command.stderr
        report=json.loads(command.stdout);assert report['summary']['inspected_file_count']==len(report['files'])==1
        reports.append(report['files'][0]['offenses'])
    added,improved=module['classify'](reports[0],reports[1],before,current)
    row={'path':path,'baseline_sha256':hashlib.sha256(before.encode()).hexdigest(),'candidate_sha256':hashlib.sha256(current.encode()).hexdigest(),'baseline':reports[0],'candidate':reports[1],'new_offenses':added,'improved_metrics':improved};rows.append(row)
Path('/tmp/call-center-pause-policy-rubocop.json').write_text(json.dumps(rows,indent=2)+'\n')
assert all(not row['new_offenses'] for row in rows),json.dumps(rows)
print(json.dumps({'files':len(rows),'new_offenses':0,'native_configuration_unchanged':True}))
