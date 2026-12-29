require 'rails_helper'

RSpec.describe 'JRC IVR and DID routing' do
  let(:client) { instance_double(Pabx::Client) }
  let(:mapping) { Pabx::ScopeMapping.new(instance_double(TelephonyIntegration, pabx_settings:{'expected_tenant'=>'17'})) }
  let(:catalog) { Pabx::BrdCatalog.new(mapping) }
  let(:menu) do
    {'id'=>7, 'accountcode'=>17, 'nome'=>'Atendimento', 'audio_id'=>2, 'audio'=>{'id'=>2,'alias'=>'Saudação', 'password'=>'forbidden'},
     'timeout'=>10, 'repeticao'=>1,'ddr'=>0, 'opcoes'=>[
     {'opcao'=>1,'redir'=>'R','via'=>'SIP','destino'=>{'id'=>14,'tipo'=>'Ramal'}},
     {'opcao'=>2,'redir'=>'Q','via'=>'QUEUE','destino'=>{'id'=>31,'tipo'=>'Grupo de ramais'}},
     {'opcao'=>3,'redir'=>'U','via'=>'URA','destino'=>{'id'=>15,'tipo'=>'URA'}},
     {'opcao'=>4,'redir'=>'H','via'=>'HORARIO','destino'=>{'id'=>4,'tipo'=>'Regra de horário'}},
     {'opcao'=>99,'redir'=>'F','via'=>'FUCAOINTERNA','destino'=>{'tipo'=>'Funcao interna'},'forward_num'=>'hangup'}
    ]}
  end
  let(:did) { {'accountcode'=>17,'id'=>8,'did'=>'559999999991','obs'=>'Central','via'=>'T','forward_alias'=>4,'secret'=>'forbidden'} }
  let(:options) { instance_double(JrcContactCenter::PabxPublicationOptions) }
  def load_row(resource)
    catalog.fetch(client,resource,page:1)[:rows].first.deep_stringify_keys
  end
  def probe(plan)
    Pabx::BrdPublicationProbe.new(client,mapping,plan)
  end
  def remove(resource)
    source=load_row(resource)
    {'resource'=>resource,'operation'=>'delete','links'=>[],'fields'=>{},'source'=>source.except('did'),'external_id'=>source['id'],'number'=>source['did']}
  end
  before do
    allow(client).to receive(:request).with(:get,'/api/v1/admin/uras').and_return([menu])
    allow(client).to receive(:request).with(:get,'/api/v1/dids').and_return([did])
  end
  it 'reads all 5 IVR targets and filters nested fields' do
    row=load_row('ivr')
    expect(row['options'].pluck('redirect')).to eq(%w[R Q U H F])
    expect(row['audio_label']).to eq('Saudação')
    expect(row.to_json).not_to include('unconfirmed','forbidden')
    expect(row['options'].none? { |o| o['unconfirmed'] }).to be(true)
  end
  it 'rejects foreign audio and conflicting sound IDs' do
    menu['audio']['id']=3
    expect { load_row('ivr') }.to raise_error(Pabx::Error)
    menu['audio'].merge!('id'=>2,'accountcode'=>18)
    expect { load_row('ivr') }.to raise_error(Pabx::Error)
  end
  it 'never turns unsupported internal functions into hangup' do
    menu['opcoes'].last['forward_num']='other'
    expect(load_row('ivr').fetch('options').last['unconfirmed']).to be(true)
  end
  it 'reads the DID schedule kind without guessing a local schedule' do
    expect(load_row('numbers')).to include('via'=>'T','name'=>'•••• 9991','description'=>'Central','unconfirmed'=>true)
    expect(load_row('numbers')).not_to have_key('route_ref')
    did.merge!('via'=>'P','can_delete'=>0)
    expect(load_row('numbers')).to include('via'=>'P','deletable'=>false)
  end
  it 'translates 5 different keys to the bRd write schema' do
    %w[extensions queues ivr hours audio].zip([14,31,15,4,2]).each_with_index do |(type,id),i|
      allow(options).to receive(:option).with(type,i+1,**(type == "hours" ? { routing: true } : {})).and_return({'external_id'=>id.to_s,'kind'=>'aud'})
    end
    draft={'audio'=>5,'name'=>'Atendimento','timeout'=>'10','repeat'=>'1','ddr'=>'0','routes'=>%w[extensions queues ivr hours hangup].zip([1,2,3,4,99]).map{|k,n|{'key'=>n,'type'=>k,'target'=>n}}}
    fields=JrcContactCenter::PabxPublicationPlan.new('ivr',options,draft).call['fields']
    expect(fields['opcao'].pluck('redir')).to eq(%w[R Q U H F])
    expect(fields['opcao'][3]['horario']).to eq(4)
    expect(Pabx::BrdMenuGuard.new(nil).matches?(fields,load_row('ivr').deep_symbolize_keys,menu)).to be(true)
    draft['routes'].last['key']=4
    expect {JrcContactCenter::PabxPublicationPlan.new('ivr',options,draft).call}.to raise_error(JrcContactCenter::OperationError)
  end
  it 'blocks stale imported IVR routes before replacing the menu' do
    plan=remove('ivr').merge('operation'=>'update','fields'=>{'opcao'=>[]})
    expect(probe(plan).before.length).to eq(64)
    menu['opcoes'].delete_at(2)
    expect {probe(plan).before}.to raise_error(JrcContactCenter::OperationError)
  end
  it 'requires a separate scoped confirmation for schedules' do
    schedule={'id'=>4,'nome'=>'Comercial','accountcode'=>17}
    allow(client).to receive(:request).with(:get,'/api/v1/admin/expediente').and_return([schedule])
    allow(client).to receive(:request).with(:get,'/api/v1/admin/times/4').and_return(schedule.dup,schedule.merge('nome'=>'Other'),schedule.merge('accountcode'=>18))
    plan=remove('numbers').merge('operation'=>'update','links'=>[{'resource'=>'hours','external_id'=>'4','name'=>'Comercial'}])
    expect(probe(plan).before.length).to eq(64)
    expect {probe(plan).before}.to raise_error(JrcContactCenter::OperationError)
    expect {probe(plan).before}.to raise_error(Pabx::Error)
  end
  {'ivr'=>['/api/v1/admin/uras','7','URA excluída com sucesso.'],'numbers'=>['/api/v1/dids','8','DID deletado com sucesso.']}.each do |resource,(path,id,msg)|
    it "validates the #{resource} delete endpoint and exact acknowledgement" do
      command=Pabx::BrdCommand.new(remove(resource))
      expect(command.path).to eq("#{path}/delete/#{id}")
      expect(command.verb).to be(:delete)
      expect(command.encode({})).to be_nil
      expect(Pabx::BrdCommand.deletion_confirmed?(resource,{'message'=>msg})).to be(true)
      [{'message'=>'ok'},{'message'=>msg,'errors'=>['in use']},{'message'=>msg,'status'=>'error'}].each do |x|
        expect(Pabx::BrdCommand.deletion_confirmed?(resource,x)).to be(false)
      end
    end
    it "checks the actual #{resource} absence before local removal" do
      plan=remove(resource)
      expect(probe(plan).before.length).to eq(64)
      expect(probe(plan).after(id)).to be_nil
      allow(client).to receive(:request).with(:get,path).and_return([(resource=='ivr' ? menu : did).merge('id'=>34)],[])
      expect(probe(plan).after(id)).to be_nil
      expect(probe(plan).after(id)).to eq(id:id)
    end
    it "rejects tenant omissions or prohibitions for #{resource} deletions" do
      plan=remove(resource)
      row=resource=='ivr' ? menu : did
      row['can_delete']=false
      expect {probe(plan).before}.to raise_error(JrcContactCenter::OperationError)
      row.delete('accountcode')
      expect {probe(plan).before}.to raise_error(Pabx::Error)
    end
  end
end

RSpec.describe 'Scoped publication of IVR and DID changes' do
  let(:controller) { Api::V1::Accounts::JrcContactCenter::PabxPublicationsController.new }
  let(:input) { {'remove'=>true,'confirm_id'=>'12','catalog_revision'=>'abc','source'=>34} }
  let(:account_user) { AccountUser.new(account_id: 1, role: :agent).tap { |u| u.jrc_module_limits={'denied'=>[]} } }
  let(:context) { {account_user:account_user,account:double('account')} }
  let(:options) { JrcContactCenter::PabxPublicationOptions.new(context:context,unit:1,origin:'test',scope:{},rule:{},access:nil) }
  let(:entry) { double(id:34,external_id:'12',content:{'id'=>'12','name'=>'•••• 0001','did'=>'551100000001','route_code'=>'T','route_ref'=>'5'}.to_json,attributes:{'id'=>34}) }
  let(:hour) { double(id:7,attributes:{'id'=>7},external_id:'5',content:{'id'=>'5','name'=>'Comercial'}.to_json) }
  let(:publisher) { JrcContactCenter::PabxPublisher.new(context:context,resource:'numbers') }
  before do
    allow(options).to receive(:entries).and_return(double(order:[]))
    allow(options).to receive(:queues).and_return(double(order:[]))
    allow(options).to receive(:entries).with('numbers').and_return(double(order:[entry],find:entry))
    allow(options).to receive(:entries).with('hours').and_return(double(order:[hour],find:hour))
    publisher.instance_variable_set(:@options,options)
  end
  it 'allows only the exact typed delete input for the correct resource' do
    %w[ivr numbers].each do |r|
      controller.params=ActionController::Parameters.new(resource:r,draft:input)
      expect(controller.send(:attributes)).to eq(input)
    end
    [['queues',input],['ivr',input.merge('remove'=>'true')],['numbers',input.merge('target'=>2)],['numbers',input.except('confirm_id')]].each do |r,d|
      controller.params=ActionController::Parameters.new(resource:r,draft:d)
      expect{controller.send(:attributes)}.to raise_error(ActionController::BadRequest)
    end
  end
  it 'never returns unmasked DIDs or raw destination references' do
    row=options.choices('numbers').fetch('numbers').first
    expect(row).to include('name'=>'•••• 0001','destination'=>'hours','target'=>7)
    expect(row.keys & %w[did route_code route_ref]).to be_empty
    expect(row['catalog_revision'].size).to eq(64)
    expect(row.to_json).not_to include('551100000001')
  end
  it 'requires both delete permissions even for an existing imported record' do
    %w[pabx.delete call_center.delete].each do |permission|
      account_user.jrc_module_limits={'denied'=>[permission]}
      expect(options.choices('numbers')['numbers'].first).not_to have_key('catalog_revision')
      expect{publisher.send(:allowed!,{'operation'=>'delete'})}.to raise_error(Pundit::NotAuthorizedError)
    end
  end
  it 'binds a deletion to the revision and the external id, not its local id' do
    token=options.choices('numbers')['numbers'].first.fetch('catalog_revision')
    valid=input.merge('catalog_revision'=>token)
    expect(publisher.send(:prepare,valid)).to include('external_id'=>'12','operation'=>'delete','resource'=>'numbers')
    [input,valid.merge('confirm_id'=>'34')].each do |bad|
      expect{publisher.send(:prepare,bad)}.to raise_error(JrcContactCenter::OperationError)
    end
  end
  it 'prepares a standard DID destination and rejects a missing custom schedule' do
    plan=publisher.send(:prepare,{'source'=>34,'destination'=>'hours','target'=>7})
    expect(plan['fields']).to eq('did_destino'=>'T','times'=>5)
    expect{publisher.send(:prepare,{'source'=>34,'destination'=>'custom','target'=>7})}.to raise_error(ActiveRecord::RecordNotFound)
    allow(options).to receive(:rule).and_return({'custom_groups'=>[{'id'=>7, 'name'=>'Autorizado'}]})
    exact=publisher.send(:prepare,{'source'=>34,'destination'=>'custom','target'=>7})
    expect(exact['fields']).to eq('did_destino'=>'P','regras'=>7)
    expect{publisher.send(:prepare,{'source'=>34,'destination'=>'custom','target'=>8})}.to raise_error(ActiveRecord::RecordNotFound)
  end
end
