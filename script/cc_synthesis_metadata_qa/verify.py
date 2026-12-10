"""Exact native API scope only; never a full-product or image-release gate."""
from collections import Counter
import json,sys
from pathlib import Path
EXPECTED={
 'spec/requests/api/v1/accounts/jrc_contact_center/audio_synthesis_configuration_spec.rb':12,
 'spec/requests/api/v1/accounts/jrc_contact_center/audio_assets_spec.rb':14,
 'spec/services/jrc_ai/speech_synthesis/configuration_spec.rb':15,
 'spec/services/jrc_ai/account_provider_spec.rb':6,
}
def verify(actual,collected):
    summary=actual['summary']
    expected={row['id']:(row['full_description'],row['file_path'],row['line_number']) for row in collected['examples']}
    received={row['id']:(row['full_description'],row['file_path'],row['line_number']) for row in actual['examples']}
    assert len(expected)==len(collected['examples'])==len(received)==len(actual['examples'])==summary['example_count']==47
    assert expected==received
    assert all(summary[key]==0 for key in ['failure_count','pending_count','errors_outside_of_examples_count'])
    assert all(row['status']=='passed' for row in actual['examples'])
    counts=Counter(row['file_path'].removeprefix('./') for row in actual['examples'])
    assert dict(counts)==EXPECTED
    return {'native_examples':47,'new_unit_API_examples':12,'files':dict(counts),'failures':0,'pending':0,'outside_errors':0,
            'scope':'native unit speech metadata and unchanged audio/account-provider contracts',
            'Vue_reexecuted':False,'Chrome_reexecuted':False,'Docker_built':False,
            'whole_synthesis_wizard_accepted':False,'whole_product_accepted':False,'external_homologated':False}
if __name__=='__main__':
    result=verify(json.loads(Path('/tmp/cc-synthesis-rspec.json').read_text()),
                  json.loads(Path('/tmp/cc-synthesis-rspec-collection.json').read_text()))
    Path('/tmp/cc-synthesis-verified.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result))
