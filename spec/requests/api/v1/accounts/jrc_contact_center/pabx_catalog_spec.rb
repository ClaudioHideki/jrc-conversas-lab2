require 'rails_helper'

RSpec.describe 'Control Desk bRd catalog', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:role) { create(:custom_role, account: account, permissions: %w[jrc_contact_center_view jrc_contact_center_administer]) }
  let(:headers) { actor.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/pabx_catalog" }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Synthetic', code: 'SYN') }
  let(:configuration) { { 'enabled' => true, 'expected_tenant' => '41', 'base_url' => 'https://synthetic.example.test' } }
  let(:client) { instance_double(Pabx::Client) }
  let(:dashboard) { { 'status' => 'ok', 'filters' => { 'accountcode' => 41 } } }
  let(:queue) { { 'id' => 27, 'name' => 'Synthetic support', 'accountcode' => 41, 'internal' => 'never-return-this' } }
  let(:rows) { [queue] }
  let(:payload) { { 'status' => 'ok', 'queues' => rows } }
  let(:local) { JrcContactCenter::Queue.create!(account: account, unit: unit, name: 'Kept local', code: 'Q1') }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles')
    member.update!(custom_role: role)
    create(:telephony_integration, account: account, pabx_settings: configuration, pabx_username: 'synthetic', pabx_password: SecureRandom.hex)
    allow(Pabx::Client).to receive(:new).and_return(client)
    allow(client).to receive(:with_verified_session).and_yield
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension').and_return(dashboard)
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-queue').and_return(payload)
    allow(client).to receive(:request).with(:get, '/api/v1/admin/filas').and_return([])
  end

  around do |example|
    with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => account.id.to_s) { example.run }
  end

  it 'requires an explicit opt-in for this account and never reads another account' do
    expect(Pabx::Client).not_to receive(:new)
    with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => (account.id + 1).to_s) do
      get "#{base}/queues", headers: headers
      expect(response.parsed_body['state']).to eq('disabled')
    end
    get "/api/v1/accounts/#{create(:account).id}/jrc_contact_center/pabx_catalog/queues", headers: headers
    expect(response).not_to have_http_status(:ok)
  end

  it 'denies ordinary agents and stale access without leaking provider data' do
    agent = create(:user, :contact_center_eligible, account: account, role: :agent)
    expect(Pabx::Client).not_to receive(:new)
    get "#{base}/queues", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
  end

  it 'discards an observation when the role is revoked during the read' do
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-queue') do
      JrcContactCenter::AccessGrant.find_by!(account_user: member).update!(eligible: false)
      payload
    end
    get "#{base}/queues", headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include('Synthetic support')
  end

  it 'rejects a divergent dashboard before querying queues' do
    dashboard['accountcode'] = 'foreign'
    expect(client).not_to receive(:request).with(:get, '/api/v1/admin/dashboard-queue')
    get "#{base}/queues", headers: headers
    expect(response.parsed_body['state']).to eq('mismatch')
  end

  it 'rejects mixed accounts and ambiguous external ids' do
    rows << queue.merge('id' => 43, 'accountcode' => 42)
    get "#{base}/queues", headers: headers
    expect(response.parsed_body['state']).to eq('mismatch')
    rows[1] = queue.dup
    get "#{base}/queues", headers: headers
    expect(response.parsed_body['state']).to eq('invalid')
    expect(response.body).not_to include('Synthetic support')
  end

  it 'compares queues, detects absent ids and retains existing associations' do
    local.update!(external_ref: 'brd:queue:66')
    get "#{base}/queues", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('no-store')
    expect(response.parsed_body.fetch('missing').pluck('id')).to eq([local.id])
    expect(response.parsed_body.fetch('available')).to be_empty
    expect(response.body).not_to include('never-return-this')
    expect(local.reload.external_ref).to eq('brd:queue:66')
  end

  it 'only returns display fields, including masked numbers' do
    allow(client).to receive(:request).with(:get, '/api/v1/dids').and_return([{ 'id' => 3, 'did' => '55500001234', 'secret' => 'never-return-this' }])
    get "#{base}/numbers", headers: headers
    expect(response.parsed_body.fetch('items')).to eq([{ 'id' => '3', 'name' => '•••• 1234' }])
  end

  it 'projects extensions, audio, schedules and IVRs without leaking auxiliary fields' do
    {
      'extensions' => ['ramais', { 'ramais' => [{ 'id' => 1, 'alias' => '100', 'password' => 'never-return-this' }] }],
      'audio' => ['audios', [{ 'id' => 2, 'alias' => 'Greeting' }]],
      'hours' => ['expediente', [{ 'id' => 3, 'nome' => 'Hours', 'accountcode' => 41 }]],
      'ivr' => ['uras', [{ 'id' => 4, 'nome' => 'IVR', 'accountcode' => 41 }]]
    }.each do |key, (path, data)|
      allow(client).to receive(:request).with(:get, "/api/v1/admin/#{path}").and_return(data)
      get "#{base}/#{key}", headers: headers
      expect(response.parsed_body.fetch('items').sole.keys).to match_array(%w[id name])
    end
  end

  it 'rechecks the remote queue and refuses to import a changed snapshot or foreign unit' do
    unit
    get "#{base}/queues", headers: headers
    source = response.parsed_body.fetch('items').sole
    values = { remote_id: '27', revision: source.fetch('revision'), mode: 'create', unit_id: unit.id + 1 }
    post "#{base}/queues", headers: headers, params: values, as: :json
    expect(response).to have_http_status(:conflict)
    queue['name'] = 'Changed'
    post "#{base}/queues", headers: headers, params: values.merge(unit_id: unit.id), as: :json
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::Queue.where(account: account)).to be_empty
  end

  it 'creates only one inactive local queue, ignores client attributes and writes a native audit' do
    unit
    get "#{base}/queues", headers: headers
    source = response.parsed_body.fetch('items').sole
    values = { remote_id: '27', revision: source.fetch('revision'), mode: 'create', unit_id: unit.id, status: 'active', name: 'Ignored' }
    post "#{base}/queues", headers: headers, params: values, as: :json
    expect(response).to have_http_status(:ok)
    record = JrcContactCenter::Queue.where(account: account).sole
    expect(record).to have_attributes(name: 'Synthetic support', external_ref: 'brd:queue:27', status: 'inactive', unit_id: unit.id)
    expect(Audited.audit_class.where(auditable: record, user: actor, action: 'create')).to exist
    post "#{base}/queues", headers: headers, params: values, as: :json
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::Queue.where(account: account).count).to eq(1)
  end

  it 'links only the selected local voice queue and refuses a stale revision' do
    local
    get "#{base}/queues", headers: headers
    source = response.parsed_body.fetch('items').sole
    values = { remote_id: '27', revision: source.fetch('revision'), mode: 'link', unit_id: unit.id, queue_id: local.id }
    post "#{base}/queues", headers: headers, params: values.merge(local_revision: 'wrong'), as: :json
    expect(response).to have_http_status(:conflict)
    post "#{base}/queues", headers: headers, params: values.merge(local_revision: response_revision), as: :json
    expect(response).to have_http_status(:ok)
    expect(local.reload).to have_attributes(name: 'Kept local', external_ref: 'brd:queue:27')
  end

  def response_revision
    JrcContactCenter::ConfigurationRevision.token(local.reload)
  end

  describe 'reviewed queue imports' do
    def directory
      @directory ||= [
        { 'id' => 28, 'accountcode' => 41, 'qId' => 7012, 'descricao' => 'Loja' },
        { 'id' => 27, 'accountcode' => 41, 'qId' => 6001, 'descricao' => 'Suporte (0800 000 0000 / 11999990000)', 'secret' => 'never-return-this' }
      ]
    end

    before do
      local
      queue['name'] = '71'
      rows << queue.merge('name' => '72', 'id' => 28)
      allow(client).to receive(:request).with(:get, '/api/v1/admin/filas').and_return('filas' => directory)
    end

    def batch
      get "#{base}/queues", headers: headers
      response.parsed_body.fetch('items').map { |item| { remote_id: item.fetch('id'), mode: 'create', revision: item.fetch('revision') } }
    end

    def submit_batch(items)
      post "#{base}/queues", headers: headers, params: { unit_id: unit.id, items: items }, as: :json
    end

    it 'joins by provider ID and exposes only safe labels, numbers and references' do
      get "#{base}/queues", headers: headers
      expect(response.parsed_body.fetch('items').first).to include('id' => '27', 'technical_name' => '71', 'name' => 'Suporte', 'number' => '6001')
      expect(response.body).not_to match(/0800|1199999|never-return-this/)
    end

    it 'creates and links in one recheck, preserves the local configuration' do
      items = batch
      items.last.merge!(mode: 'link', queue_id: local.id, local_revision: response_revision)
      expect(client).to receive(:request).with(:get, '/api/v1/admin/filas').once.and_return(directory)
      submit_batch(items)
      expect(response.parsed_body).to include('state' => 'saved', 'count' => 2, 'provider_applied' => false)
      created = JrcContactCenter::Queue.find_by!(account: account, external_ref: 'brd:queue:27')
      expect(created).to have_attributes(name: 'Suporte', status: 'inactive', code: 'BRD-27', unit_id: unit.id)
      expect(local.reload).to have_attributes(name: 'Kept local', external_ref: 'brd:queue:28')
    end

    it 'imports ten once and reports existing links instead of duplicating them' do
      8.times { |i| rows << queue.merge('id' => i + 30, 'name' => "Synthetic #{i}") }
      items = batch
      submit_batch(items)
      expect(response.parsed_body['count']).to eq(10)
      submit_batch(items)
      expect(response).to have_http_status(:conflict)
      get "#{base}/queues", headers: headers
      expect(response.parsed_body.fetch('items').pluck('local').compact.length).to eq(10)
    end

    it 'rolls back an earlier creation if the last label changed' do
      items = batch
      directory.first['descricao'] = 'Different'
      expect { submit_batch(items) }.not_to change(JrcContactCenter::Queue, :count)
      expect(response).to have_http_status(:conflict)
    end

    it 'rolls back links and audits if a later local queue has changed' do
      items = batch
      items.last.merge!(mode: 'link', queue_id: local.id, local_revision: response_revision)
      local.update!(name: 'Edited before confirmation')
      expect { submit_batch(items) }.not_to change(Audited.audit_class, :count)
      expect(response).to have_http_status(:conflict)
      expect(JrcContactCenter::Queue.where(account: account).count).to eq(1)
      expect(local.reload.external_ref).to be_blank
    end

    it 'rejects a different unit even with a matching queue revision' do
      items = batch
      items.last.merge!(mode: 'link', queue_id: local.id, local_revision: response_revision)
      other = JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Other', code: 'B')
      post "#{base}/queues", headers: headers, params: { unit_id: other.id, items: items }, as: :json
      expect(response).to have_http_status(:conflict)
      expect(JrcContactCenter::Queue.where(unit: other)).to be_empty
      expect(local.reload.external_ref).to be_blank
    end

    it 'rejects duplicate remote or local IDs and excessive or empty selections' do
      items = batch
      links = items.map { |item| item.merge(mode: 'link', queue_id: local.id, local_revision: response_revision) }
      [[], items * 26, items * 2, links].each do |selection|
        submit_batch(selection)
        expect(response).to have_http_status(:bad_request)
      end
      expect(local.reload.external_ref).to be_blank
    end

    it 'fails closed on mismatched tenants and ambiguous administrative results' do
      directory << directory.first.dup
      get "#{base}/queues", headers: headers
      expect(response.parsed_body['state']).to eq('invalid')
      directory.last['accountcode'] = 42
      get "#{base}/queues", headers: headers
      expect(response.parsed_body['state']).to eq('mismatch')
    end

    it 'keeps the verified dashboard usable without administrative read access' do
      allow(client).to receive(:request).with(:get, '/api/v1/admin/filas').and_raise(Pabx::Error, 'FORBIDDEN')
      get "#{base}/queues", headers: headers
      expect(response.parsed_body.fetch('items').pluck('name')).to eq(%w[71 72])
    end
  end
end
