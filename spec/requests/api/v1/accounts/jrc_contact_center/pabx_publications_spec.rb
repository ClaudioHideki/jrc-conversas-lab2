require 'rails_helper'

RSpec.describe 'Control Desk explicit PABX publication', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:grants) { %w[jrc_contact_center_view jrc_contact_center_administer jrc_contact_center_publish] }
  let(:role) { create(:custom_role, account: account, permissions: grants) }
  let(:headers) { actor.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/pabx_publications" }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Synthetic', code: 'SYN') }
  let(:other) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Other', code: 'OTH') }
  let(:client) { instance_double(Pabx::Client) }
  let(:settings) { { 'enabled' => true, 'expected_tenant' => '41', 'base_url' => 'https://synthetic.example.test' } }
  let(:integration) do
    create(:telephony_integration, account: account, pabx_settings: settings, pabx_username: 'synthetic', pabx_password: SecureRandom.hex)
  end
  let(:rule) do
    { issuer_company_id: nil, business_unit_id: nil, resources: %w[extensions numbers ivr audio hours queues], trunks: [5], queues: [8] }
  end
  let(:contract) do
    { account_id: account.id, integration_id: integration.id, accountcode: '41', url: settings['base_url'],
      units: { unit.id.to_s => rule, other.id.to_s => rule } }
  end
  let(:dashboard) { { 'status' => 'ok', 'filters' => { 'accountcode' => 41 } } }
  let(:hours) { [] }
  let(:period) { { 'dias' => '1,2', 'hour_ini' => '08:00:00', 'hour_fin' => '16:00:00' } }
  let(:group) { { 'id' => 8, 'accountcode' => 41, 'nome' => 'Support' } }
  let(:form) { { name: 'Support', days: [1, 2], start: '08:00', end: '16:00' } }
  let(:entries) { JrcContactCenter::PabxEntry.where(account: account) }
  let(:ledger) { JrcContactCenter::PabxPublication.where(account: account) }
  let(:origin) { Digest::SHA256.hexdigest([account.id, integration.id, settings['base_url'], '41', '41'].to_json) }
  let(:audio) { [{ 'id' => 6, 'alias' => 'Greeting', 'type' => 'aud' }] }
  let(:extensions) { [{ 'id' => 9, 'alias' => '101', 'alias_name' => 'Team' }] }
  let(:numbers) { [{ 'id' => 10, 'did' => '551100001111' }] }
  let(:menus) { [] }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles')
    member.update!(custom_role: role)
    allow(Pabx::Client).to receive(:new).and_return(client)
    allow(client).to receive(:with_publication_session).and_yield
    {
      'admin/dashboard-extension' => dashboard, 'admin/ramais' => { 'ramais' => extensions }, 'dids' => numbers,
      'admin/audios' => audio, 'admin/uras' => menus, 'admin/expediente' => hours, 'admin/ramais/my-trunks' => { 'troncos' => [{ 'id' => 5 }] },
      'admin/expediente/8' => { 'success' => true, 'data' => { 'grupo' => group, 'semana' => period, 'sabado' => nil, 'domingo' => nil } },
      'admin/dashboard-queue' => { 'status' => 'ok', 'queues' => [{ 'id' => 8, 'name' => '201', 'accountcode' => 41 }] },
      'admin/filas' => [{ 'id' => 8, 'name' => '201', 'descricao' => 'Support' }]
    }.each { |path, data| allow(client).to receive(:request).with(:get, "/api/v1/#{path}").and_return(data) }
  end

  around do |example|
    with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => account.id.to_s, 'JRC_BRD_PUBLISH_SCOPE' => contract.to_json) { example.run }
  end

  def imported(resource, external, name, extra = {}, owner = unit)
    entries.create!(resource: resource, unit: owner, origin: origin, external_id: external.to_s,
                    scope_snapshot: JrcContactCenter::ConfigurationAuditSnapshot.capture(owner).fetch('scope'),
                    content: { id: external.to_s, name: name }.merge(extra).to_json)
  end

  def review(resource, draft)
    post "#{base}/#{resource}/review", headers: headers, params: { unit_id: unit.id, draft: draft }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['state']).to eq('review')
    expect(response.headers['Cache-Control']).to include('no-store')
    response.parsed_body.slice('revision', 'expires').merge(draft: draft, unit_id: unit.id, confirm: true)
  end

  def publish(resource, body)
    post "#{base}/#{resource}/publish", headers: headers, params: body, as: :json
  end

  describe 'extension lifecycle' do
    let(:sip) { create(:sip_credential, account: account, user: actor, extension: '101', call_history_extension: '101') }
    let(:source) { imported('extensions', 9, '101') }
    let(:revision) { JrcContactCenter::PabxPublisher.sip_revision(sip) }
    let(:removal) { { source: source.id, credential_id: sip.id, credential_revision: revision, remove: true, extension: '101' } }

    it 'changes local access only, preserves the password and rejects stale requests' do
      expect(client).not_to receive(:deliver)
      password = sip.password
      body = { credential_id: sip.id, revision: revision, enabled: false, confirm: true }
      post "#{base}/extensions/access", headers: headers, params: body, as: :json
      expect(response).to have_http_status(:ok)
      expect(sip.reload.enabled?).to be(false)
      expect(sip.password).to eq(password)
      post "#{base}/extensions/access", headers: headers, params: body.merge(enabled: true), as: :json
      expect(response).not_to have_http_status(:ok)
      body.merge!(enabled: true, revision: JrcContactCenter::PabxPublisher.sip_revision(sip))
      post "#{base}/extensions/access", headers: headers, params: body, as: :json
      expect(sip.reload.enabled?).to be(true)
      expect(Audited.audit_class.where(auditable: sip, associated: account, comment: 'jrc_contact_center_extension_v1').count).to eq(2)
    end

    it 'deletes only after confirmation and a second observation, never twice' do
      body = review('extensions', removal)
      expect(client).to receive(:deliver).once do |command|
        expect(command.verb).to eq(:delete)
        expect(command.path).to eq('/api/v1/admin/ramais/delete/9')
        expect(command.encode({})).to be_nil
        extensions.clear
        { 'message' => 'Ramal deletado com sucesso' }
      end
      publish('extensions', body)
      expect(response.parsed_body['state']).to eq('confirmed')
      expect(account.sip_credentials.exists?(sip.id)).to be(false)
      expect(entries.exists?(source.id)).to be(false)
      expect(ledger.last.operation).to eq('delete')
      publish('extensions', body)
      expect(response).not_to have_http_status(:ok)
    end

    it 'refuses a wrong number, missing confirmation, foreign unit or foreign SIP credential' do
      expect(client).not_to receive(:deliver)
      foreign = create(:account)
      outsider = create(:sip_credential, account: foreign, user: create(:user, account: foreign))
      post "#{base}/extensions/access", headers: headers, params: { credential_id: outsider.id, enabled: false, confirm: true,
                                                                  revision: JrcContactCenter::PabxPublisher.sip_revision(outsider) }, as: :json
      expect(outsider.reload.enabled?).to be(true)
      post "#{base}/extensions/review", headers: headers, params: { unit_id: other.id, draft: removal }, as: :json
      expect(response).not_to have_http_status(:ok)
      post "#{base}/extensions/review", headers: headers, params: { unit_id: unit.id, draft: removal.merge(extension: '102') }, as: :json
      expect(response).not_to have_http_status(:ok)
      publish('extensions', review('extensions', removal).merge(confirm: false))
      expect(response).not_to have_http_status(:ok)
    end

    it 'preserves the local rows when dependencies prevent deletion' do
      body = review('extensions', removal)
      allow(client).to receive(:deliver).and_raise(Pabx::Error.new('INVALID_REQUEST'))
      publish('extensions', body)
      expect(response.parsed_body['state']).to eq('rejected')
      expect(sip.reload).to be_persisted
      expect(source.reload).to be_persisted
    end

    it 'keeps local data and prevents a duplicate send after transport failure' do
      body = review('extensions', removal)
      expect(client).to receive(:deliver).once.and_raise(Pabx::Error.new('TIMEOUT'))
      publish('extensions', body)
      expect(response.parsed_body['state']).to eq('uncertain')
      publish('extensions', body)
      expect(response).not_to have_http_status(:ok)
      expect(sip.reload).to be_persisted
      expect(source.reload).to be_persisted
    end

    it 'keeps the local record until the provider catalog confirms removal' do
      body = review('extensions', removal)
      allow(client).to receive(:deliver).and_return('message' => 'Ramal deletado com sucesso')
      publish('extensions', body)
      expect(response.parsed_body['state']).to eq('accepted')
      expect(sip.reload).to be_persisted
      expect(source.reload).to be_persisted
    end
  end

  it 'separates read opt-in, publication and native administrator access' do
    expect(client).not_to receive(:deliver)
    with_modified_env('JRC_BRD_PUBLISH_SCOPE' => nil) do
      get "#{base}/hours", headers: headers
      expect(response.parsed_body['state']).to eq('disabled')
      post "#{base}/hours/review", headers: headers, params: { unit_id: unit.id, draft: form }, as: :json
      expect(response).not_to have_http_status(:ok)
    end
    member.update!(custom_role: nil)
    get "#{base}/hours", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'revalidates the whole form, scope, expiry and server confirmation before dispatch' do
    expect(client).not_to receive(:deliver)
    body = review('hours', form)
    [body.merge(unit_id: other.id), body.merge(draft: form.merge(end: '17:00')), body.merge('expires' => 1)].each do |values|
      publish('hours', values)
      expect(response).to have_http_status(:conflict)
    end
    publish('hours', body.merge(confirm: false))
    expect(response).not_to have_http_status(:ok)
    expect(ledger).to be_empty
  end

  it 'writes one schedule, checks the detail and creates an encrypted local mirror and scoped audit' do
    body = review('hours', form)
    expect(ledger).to be_empty
    expect(client).to receive(:deliver).once do |command|
      expect(ledger.sole.state).to eq('sending')
      expect(command.verb).to eq(:post)
      expect(command.path).to eq('/api/v1/admin/expediente/store')
      expect(JSON.parse(command.encode({}))).to eq('nome' => 'Support', 'semana' => [1, 2], 'hour_ini' => '08:00', 'hour_fin' => '16:00')
      hours << group
      { 'id' => 8 }
    end
    publish('hours', body)
    expect(response.parsed_body).to include('state' => 'confirmed', 'provider_applied' => true)
    expect(entries.sole.external_id).to eq('8')
    receipt = ledger.sole
    expect(receipt.ciphertext_for(:plan)).not_to include('Support')
    audits = Audited.audit_class.where(auditable: receipt, user: actor)
    expect(audits.pluck(:action)).to match_array(%w[create update])
    expect(audits.pluck(:audited_changes).to_json).not_to include('Support')
    publish('hours', body)
    expect(response).to have_http_status(:conflict)
  end

  it 'permits an audio rename but never uploads client-supplied bytes or a URL' do
    source = imported('audio', 6, 'Greeting', kind: 'aud')
    body = review('audio', { source: source.id, name: 'Welcome' })
    expect(client).to receive(:deliver).once do |command|
      expect(command.verb).to eq(:put)
      expect(command.path).to eq('/api/v1/admin/audios/update-audio/6')
      expect(JSON.parse(command.encode({}))).to eq('alias' => 'Welcome')
      audio.first['alias'] = 'Welcome'
      { 'id' => 6 }
    end
    publish('audio', body)
    expect(response.parsed_body['state']).to eq('confirmed')
    expect(JSON.parse(source.reload.content)['name']).to eq('Welcome')
    get "#{base}/audio", headers: headers, params: { unit_id: other.id }
    expect(response.parsed_body.dig('choices', 'audio')).to be_empty
  end

  it 'uses a complete DID in the selected number desk only and falls back to the masked label for invalid content' do
    imported('numbers', 10, '•••• 1111', did: '551100001111')
    imported('numbers', 11, '•••• 1111', did: 'never-show-1111')
    get "#{base}/numbers", headers: headers, params: { unit_id: unit.id, display_did: 1 }
    expect(response.headers['Cache-Control']).to include('no-store')
    rows = response.parsed_body.dig('choices', 'numbers')
    expect(rows.pluck('name')).to eq(['551100001111', '•••• 1111'])
    expect(rows.pluck('did').compact).to be_empty
    expect(response.body).not_to include('never-show')
  end

  it 'exposes a masked DID and resolves its route only through destinations in the selected unit' do
    imported('numbers', 10, '•••• 1111', did: '551100001111', route_code: 'R', route_ref: '9', description: 'Support')
    imported('extensions', 9, '101', { trunk: '5' }, other)
    get "#{base}/numbers", headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    row = response.parsed_body.dig('choices', 'numbers').sole
    expect(row).to include('name' => '•••• 1111', 'description' => 'Support')
    expect(row.keys & %w[did route_ref route_code destination target]).to be_empty
    expect(response.body).not_to include('551100001111')
  end

  it 'resolves the local destination and sends an updated description only after review' do
    did = imported('numbers', 10, '•••• 1111', did: '551100001111', route_code: 'R', route_ref: '9')
    agent = imported('extensions', 9, '101', trunk: '5')
    get "#{base}/numbers", headers: headers, params: { unit_id: unit.id }
    expect(response.parsed_body.dig('choices', 'numbers').sole).to include('destination' => 'extensions', 'target' => agent.id)
    expect(response.parsed_body.dig('choices', 'extensions').sole).not_to have_key('trunk')
    body = review('numbers', { source: did.id, destination: 'extensions', target: agent.id, name: 'Support' })
    expect(client).to receive(:deliver).once do |command|
      expect(JSON.parse(command.encode({}))).to eq('did_destino' => 'R', 'ramais' => 9, 'obs' => 'Support')
      {}
    end
    publish('numbers', body)
    expect(response).to have_http_status(:ok)
  end

  it 'uses verified local target identifiers and keeps an unobservable DID update pending' do
    did = imported('numbers', 10, '•••• 1111', did: '551100001111')
    agent = imported('extensions', 9, '101')
    body = review('numbers', { source: did.id, destination: 'extensions', target: agent.id })
    expect(client).to receive(:deliver).once do |command|
      expect(command.path).to eq('/api/v1/dids/update/10')
      expect(JSON.parse(command.encode({}))).to eq('did_destino' => 'R', 'ramais' => 9)
      {}
    end
    publish('numbers', body)
    expect(response.parsed_body).to include('state' => 'accepted', 'provider_applied' => false)
    expect(response.body).not_to include('551100001111')
    publish('numbers', body)
    expect(response).to have_http_status(:conflict)
    numbers.first.merge!('did_destino' => 'R', 'ramais' => 9)
    post "#{base}/numbers/check", headers: headers, params: { unit_id: unit.id, publication_id: ledger.sole.id }, as: :json
    expect(response.parsed_body['state']).to eq('confirmed')
  end

  it 'requires all final queue participants to belong to this unit and refuses a different company' do
    queue = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'Q1', name: 'Support', external_ref: 'brd:queue:8')
    stranger = imported('extensions', 9, '101', {}, other)
    form = { source: queue.id, extension: '201', members: [stranger.id], strategy: 'linear', wait: '0', record: '0',
             position: 'no', music: 'default', busy: '0' }
    expect(client).not_to receive(:deliver)
    post "#{base}/queues/review", headers: headers, params: { unit_id: unit.id, draft: form }, as: :json
    expect(response).not_to have_http_status(:ok)
    dashboard['filters']['accountcode'] = 42
    post "#{base}/hours/review", headers: headers, params: { unit_id: unit.id, draft: self.form }, as: :json
    expect(response).not_to have_http_status(:ok)
    expect(ledger).to be_empty
  end

  it 'sends the full membership once and does not treat an incomplete list as proof' do
    queue = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'Q1', name: 'Support', external_ref: 'brd:queue:8')
    agent = imported('extensions', 9, '101')
    body = review('queues', { source: queue.id, extension: '201', members: [agent.id], strategy: 'linear', wait: '0', record: '0',
                              position: 'no', music: 'default', busy: '0' })
    expect(client).to receive(:deliver).once do |command|
      expect(command.path).to eq('/api/v1/admin/filas/update/8')
      expect(JSON.parse(command.encode({}))).to include('selectto' => [9], 'qId' => '201')
      { 'success' => true }
    end
    publish('queues', body)
    expect(response.parsed_body['state']).to eq('accepted')
  end

  it 'rejects duplicate IVR options and checks the final routes by another read' do
    sound = imported('audio', 6, 'Greeting', kind: 'aud')
    agent = imported('extensions', 9, '101')
    route = { key: '1', type: 'extensions', target: agent.id }
    draft = { name: 'Menu', audio: sound.id, timeout: 5, repeat: 2, ddr: '0', routes: [route, route] }
    post "#{base}/ivr/review", headers: headers, params: { unit_id: unit.id, draft: draft }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    body = review('ivr', draft.merge(routes: [route]))
    expect(client).to receive(:deliver).once do |command|
      expect(command.path).to eq('/api/v1/admin/uras/store')
      expect(JSON.parse(command.encode({}))['opcao']).to eq([{ 'op' => 1, 'redir' => 'R', 'ramal' => 9 }])
      menus << { 'id' => 7, 'accountcode' => 41, 'nome' => 'Menu', 'timeout' => 5, 'repeticao' => 2, 'ddr' => '0', 'audio_id' => 6,
                 'opcoes' => [{ 'opcao' => 1, 'redir' => 'R', 'destino' => { 'id' => 9, 'tipo' => 'Ramal' } }] }
      {}
    end
    publish('ivr', body)
    expect(response.parsed_body['state']).to eq('confirmed')
  end

  it 'binds trunks to the unit and never infers success from a validation message' do
    draft = { name: 'Test', extension: '302', area: '11', trunk: 5, bloqfixo: '1', bloqcel: '1', bloqinterno: '0', bloqintl: '1' }
    post "#{base}/extensions/review", headers: headers, params: { unit_id: unit.id, draft: draft.merge(trunk: 6) }, as: :json
    expect(response).not_to have_http_status(:ok)
    body = review('extensions', draft)
    expect(client).to receive(:deliver).once do |command|
      expect(command.path).to eq('/api/v1/admin/ramais/store')
      expect(JSON.parse(command.encode({}))).to include('ramal' => '302', 'tronco' => 5, 'bloqintl' => '1')
      { 'message' => 'validation only' }
    end
    publish('extensions', body)
    expect(response.parsed_body['provider_applied']).to be(false)
    expect(ledger.sole.state).to eq('accepted')
  end

  it 'refuses a changed provider snapshot and a revoked role' do
    source = imported('audio', 6, 'Greeting', kind: 'aud')
    body = review('audio', { source: source.id, name: 'Welcome' })
    expect(client).not_to receive(:deliver)
    audio.first['alias'] = 'Other'
    publish('audio', body)
    expect(response).to have_http_status(:conflict)
    member.update!(custom_role: nil)
    publish('audio', body)
    expect(response).not_to have_http_status(:ok)
    expect(ledger).to be_empty
  end

  it 'retains an uncertain attempt without repeating the write on a timeout or replay' do
    body = review('hours', form)
    expect(client).to receive(:deliver).once.and_raise(Pabx::Error, 'TIMEOUT')
    publish('hours', body)
    expect(response.parsed_body).to include('state' => 'uncertain', 'provider_applied' => false)
    publish('hours', body)
    expect(response).to have_http_status(:conflict)
    expect(ledger.sole.state).to eq('uncertain')
  end
end
