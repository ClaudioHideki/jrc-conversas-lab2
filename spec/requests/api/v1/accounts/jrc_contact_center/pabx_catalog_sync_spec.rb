require 'rails_helper'

RSpec.describe 'Unit catalog synchronization', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:role) { create(:custom_role, account: account, permissions: %w[jrc_contact_center_view jrc_contact_center_administer]) }
  let(:headers) { actor.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/pabx_catalog" }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Synthetic', code: 'SYN') }
  let(:other) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Other', code: 'OTH') }
  let(:client) { instance_double(Pabx::Client) }
  let(:dashboard) { { 'status' => 'ok', 'filters' => { 'accountcode' => 41 } } }
  let(:extensions) { [{ 'id' => 1, 'alias' => '101', 'alias_name' => 'Synthetic agent', 'password' => 'never-store' }] }
  let(:numbers) { [{ 'id' => 1, 'did' => '+551199991234', 'via' => 'SIP' }] }
  let(:audio) { [{ 'id' => 2, 'alias' => 'Hello', 'type' => 'aud', 'filename' => 'never-store' }] }
  let(:option) { { 'opcao' => 1, 'redir' => 'R', 'forward_num' => 'never-store', 'destino' => { 'tipo' => 'Ramal', 'id' => 1 } } }
  let(:ivr) { [{ 'id' => 3, 'accountcode' => 41, 'nome' => 'Menu', 'audio_id' => 2, 'timeout' => 5, 'opcoes' => [option] }] }
  let(:group) { { 'id' => 4, 'accountcode' => 41, 'nome' => 'Hours' } }
  let(:period) { { 'dias' => '1,2,3,4,5', 'hour_ini' => '08:00:00', 'hour_fin' => '18:00:00' } }
  let(:detail) { { 'success' => true, 'data' => { 'grupo' => group.dup, 'semana' => period, 'sabado' => nil, 'domingo' => nil } } }
  let(:entries) { JrcContactCenter::PabxEntry.where(account: account) }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles')
    member.update!(custom_role: role)
    configuration = { 'enabled' => true, 'expected_tenant' => '41', 'base_url' => 'https://synthetic.example.test' }
    create(:telephony_integration, account: account, pabx_settings: configuration, pabx_username: 'synthetic', pabx_password: SecureRandom.hex)
    allow(Pabx::Client).to receive(:new).and_return(client)
    allow(client).to receive(:with_verified_session).and_yield
    allow(client).to receive(:request).with(:get, '/api/v1/admin/times').and_return('times' => [schedule])
    allow(client).to receive(:request).with(:get, '/api/v1/admin/grupos-customizados').and_return([custom])
    {
      'admin/dashboard-extension' => dashboard, 'admin/ramais' => { 'ramais' => extensions }, 'dids' => numbers,
      'admin/audios' => audio, 'admin/uras' => ivr, 'admin/expediente' => [group], 'admin/expediente/4' => detail
    }.each { |path, data| allow(client).to receive(:request).with(:get, "/api/v1/#{path}").and_return(data) }
  end

  around do |example|
    with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => account.id.to_s) { example.run }
  end

  def review(resource, target = unit)
    get "#{base}/#{resource}/review", params: { unit_id: target.id, page: 1 }, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('no-store')
    expect(response.body).not_to include('never-store')
    response.parsed_body
  end

  def selection(resource)
    review(resource).fetch('items').map { |row| row.slice('id', 'revision') }
  end

  def save(resource, items, target = unit)
    post "#{base}/#{resource}/sync", headers: headers, params: { unit_id: target.id, items: items, page: 1 }, as: :json
  end

  it 'imports each kind, checks stable repeats, audits and reads back only safe fields' do
    %w[extensions numbers audio ivr hours].each do |kind|
      items = selection(kind)
      items.first['name'] = 'never-store'
      save(kind, items)
      expect(response.parsed_body).to include('state' => 'saved', 'count' => 1, 'provider_applied' => false)
      entry = entries.find_by!(resource: kind, unit: unit)
      expect(entry.content).not_to include('never-store')
      audit = Audited.audit_class.find_by!(auditable: entry, user: actor, action: 'create')
      expect(audit.audited_changes.to_json).not_to include('551199991234')
      expect(review(kind).fetch('items').sole).to include('status' => 'same')
      get "#{base}/#{kind}/local", params: { unit_id: unit.id }, headers: headers
      expect(response.parsed_body.fetch('items').sole.fetch('id')).to eq(entry.external_id)
      expect(response.body).not_to include('551199991234')
    end
    expect(entries.count).to eq(5)
    expect(entries.find_by!(resource: 'numbers').content).to include('551199991234')
    expect(entries.find_by!(resource: 'numbers').ciphertext_for(:content)).not_to include('551199991234')
    expect(entries.find_by!(resource: 'ivr').content).to include('Ramal')
    expect(entries.find_by!(resource: 'hours').content).to include('18:00:00')
    expect(entries.find_by!(resource: 'extensions').content).to include('Synthetic agent')
    expect(JrcContactCenter::AudioAsset.where(account: account)).to be_empty
  end

  it 'reviews and imports the 40 paginated extensions without storing or logging private fields' do
    secrets = %w[secret md5secret remotesecret password pass_web two_factor_secret two_factor_recovery_codes remember_token]
    private_values = secrets.index_with { |key| "private-fixture-#{key}" }
    rows = Array.new(40) do |index|
      { 'id' => index + 1, 'accountcode' => 41, 'name' => (1000 + index).to_s, 'alias' => "Team #{index}" }.merge(private_values)
    end
    payload = { 'ramais' => { 'current_page' => 1, 'last_page' => 1, 'total' => 40, 'per_page' => 50, 'data' => rows },
                'status' => { '1000' => private_values }, 'config' => private_values, 'ramais_status' => private_values }
    allow(client).to receive(:request).with(:get, '/api/v1/admin/ramais').and_return(payload)
    output = StringIO.new
    logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new(output))
    allow(Rails).to receive(:logger).and_return(logger)
    items = selection('extensions')
    expect(items.size).to eq(40)
    preview = response.body
    save('extensions', items)
    expect(response.parsed_body).to include('state' => 'saved', 'count' => 40, 'provider_applied' => false)
    expect(entries.count).to eq(40)
    audits = Audited.audit_class.where(auditable: entries.to_a).map(&:audited_changes)
    expect(audits.size).to eq(40)
    expect([entries.map(&:content), audits].to_json).not_to include('private-fixture-')
    get "#{base}/extensions/local", params: { unit_id: unit.id }, headers: headers
    expect(response.parsed_body.fetch('items').pluck('name')).to match_array((1000..1039).map(&:to_s))
    expect([preview, response.body, output.string].join).not_to include('private-fixture-')
  end

  it 'updates by external id, refuses replay and keeps missing rows' do
    first = selection('extensions')
    save('extensions', first)
    entry = entries.sole
    save('extensions', first)
    expect(response).to have_http_status(:conflict)
    extensions.first['alias_name'] = 'Changed'
    row = review('extensions').fetch('items').sole
    expect(row).to include('status' => 'changed', 'label' => 'Changed')
    save('extensions', [row.slice('id', 'revision')])
    expect(entries.sole.id).to eq(entry.id)
    expect(entry.reload.content).to include('Changed')
    expect(Audited.audit_class.where(auditable: entry, user: actor, action: 'update')).to exist
    extensions.clear
    expect(review('extensions').fetch('missing').sole.fetch('label')).to eq('Changed')
    expect(entries.count).to eq(1)
  end

  it 'rejects stale periods, wrong group ids, malformed times and cross-tenant destinations' do
    items = selection('hours')
    period['hour_fin'] = '13:00:00'
    save('hours', items)
    expect(response).to have_http_status(:conflict)
    period['hour_fin'] = '27:00:00'
    expect(review('hours')['state']).to eq('invalid')
    detail['data']['grupo']['id'] = 9
    expect(review('hours')['state']).to eq('invalid')
    option['destino']['accountcode'] = 42
    expect(review('ivr')['state']).to eq('mismatch')
    expect(entries).to be_empty
  end

  def displayed_numbers(target = unit)
    params = { unit_id: target.id, page: 1, include_routing: 1, display_did: 1 }
    get "#{base}/numbers/review", params: params, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('no-store')
    expect(response.body).not_to include('never-store')
    response.parsed_body.fetch('items')
  end

  it 'shows the full DID only in the administrative unit view without changing revisions, storage or audit' do
    numbers.first.merge!('via' => 'T', 'secret' => 'never-store', 'forward_alias' => '4')
    original = review('numbers').fetch('items').sole
    expect(original['name']).to eq('•••• 1234')
    row = displayed_numbers.sole
    expect(row).to include('name' => '+551199991234', 'via' => 'T', 'revision' => original['revision'])
    expect(row.keys & %w[did route_name route_code route_ref forward_alias]).to be_empty
    save('numbers', [row.slice('id', 'revision')])
    expect(JSON.parse(entries.sole.content)['name']).to eq('•••• 1234')
    expect(Audited.audit_class.where(auditable: entries.sole).pluck(:audited_changes).to_json).not_to include('551199991234')

    expect(displayed_numbers(other)).to be_empty
  end

  it 'compares complete numbers with the same suffix only when requested in the owner unit' do
    save('numbers', selection('numbers'))
    get "#{base}/numbers/local", params: { unit_id: unit.id, display_did: 1 }, headers: headers
    expect(response.parsed_body.fetch('items').sole.fetch('name')).to eq('+551199991234')
    numbers.first['did'] = '0800 000-1234'
    changed = displayed_numbers.sole
    expect(changed).to include('name' => '08000001234', 'status' => 'changed')
    expect(changed.dig('local', 'name')).to eq('+551199991234')
    expect(review('numbers').to_json).not_to match(/08000001234|551199991234/)
  end

  it 'resolves only confirmed schedule references in the matching directory of this review' do
    numbers.first.merge!('via' => 'T', 'did_destino' => 'T', 'times' => '4')
    numbers << { 'id' => 2, 'did' => '08000009876', 'via' => 'P', 'did_destino' => 'P', 'regras' => 4 }
    expect(displayed_numbers.pluck('route_name')).to eq(%w[Comercial Plantão])
    numbers.first['forward_alias'] = '5'
    expect(displayed_numbers.first).not_to have_key('route_name')
    numbers.first.delete('forward_alias')
    allow(client).to receive(:request).with(:get, '/api/v1/admin/times').and_raise(Pabx::Error.new('UNAVAILABLE'))
    expect(displayed_numbers.pluck('route_name')).to eq([nil, 'Plantão'])
  end

  it 'does not grant access to a DID to a non-administrator or another account' do
    expect(Pabx::Client).not_to receive(:new)
    agent = create(:user, :contact_center_eligible, account: account, role: :agent)
    get "#{base}/numbers/review", params: { unit_id: unit.id, page: 1, display_did: 1 }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    foreign = JrcContactCenter::Unit.create!(account: create(:account), kind: 'sac', name: 'Other', code: 'OTH')
    get "#{base}/numbers/review", params: { unit_id: foreign.id, page: 1, display_did: 1 }, headers: headers
    expect(response).not_to have_http_status(:ok)
  end

  it 'rejects stale numbers even when their visible suffix matches' do
    items = selection('numbers')
    numbers.first['did'] = '+551188881234'
    save('numbers', items)
    expect(response).to have_http_status(:conflict)
    expect(entries).to be_empty
  end

  it 'rolls back the entire batch when a second item changes' do
    extensions << { 'id' => 2, 'alias' => '102' }
    items = selection('extensions')
    extensions.last['alias'] = '202'
    save('extensions', items)
    expect(response).to have_http_status(:conflict)
    expect(entries).to be_empty
    expect(Audited.audit_class.where(auditable_type: 'JrcContactCenter::PabxEntry')).to be_empty
  end

  it 'binds confirmation and ownership to one unit even for a full administrator' do
    items = selection('audio')
    save('audio', items, other)
    expect(response).to have_http_status(:conflict)
    save('audio', items)
    expect(response).to have_http_status(:ok)
    expect(review('audio', other).fetch('items')).to be_empty
    get "#{base}/audio/local", params: { unit_id: other.id }, headers: headers
    expect(response.parsed_body.fetch('items')).to be_empty
    save('audio', items, other)
    expect(response).to have_http_status(:conflict)
    expect(entries.sole.unit_id).to eq(unit.id)
  end

  it 'requires an authorized active unit before accessing the provider' do
    expect(Pabx::Client).not_to receive(:new)
    foreign = JrcContactCenter::Unit.create!(account: create(:account), kind: 'sac', name: 'Foreign', code: 'EXT')
    get "#{base}/ivr/review", params: { unit_id: foreign.id, page: 1 }, headers: headers
    expect(response).not_to have_http_status(:ok)
    agent = create(:user, :contact_center_eligible, account: account, role: :agent)
    get "#{base}/ivr/local", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    get "#{base}/queues/review", params: { unit_id: unit.id, page: 1 }, headers: headers
    expect(response).not_to have_http_status(:ok)
  end

  it 'discards the confirmation when authority is revoked during the read' do
    items = selection('audio')
    allow(client).to receive(:request).with(:get, '/api/v1/admin/audios') do
      JrcContactCenter::AccessGrant.find_by!(account_user: member).update!(eligible: false)
      audio
    end
    save('audio', items)
    expect(response).to have_http_status(:unauthorized)
    expect(entries).to be_empty
  end

  def schedule
    @schedule ||= group.merge('nome' => 'Comercial', 'secret' => 'never-store')
  end

  def custom
    @custom ||= { 'id' => 4, 'name' => 'Plantão', 'accountcode' => 41, 'password' => 'never-store' }
  end

  def directories(resource = 'hours', target = unit)
    get "#{base}/#{resource}/review", params: { unit_id: target.id, page: 1, include_routing: 1 }, headers: headers
    expect(response.body).not_to include('never-store')
    response.parsed_body
  end

  it 'keeps the three ID namespaces separate without saving remote routes' do
    result = directories
    expect(result.fetch('items').sole['name']).to eq('Hours')
    data = result.fetch('directories')
    expect(data.dig('times', 'items').sole).to eq('id' => '4', 'name' => 'Comercial', 'configured' => false)
    expect(data.dig('custom_groups', 'items').sole).to eq('id' => '4', 'name' => 'Plantão', 'configured' => false)
    expect(entries).to be_empty
  end

  it 'uses exact IDs and names with unit-specific publication scope and never includes groups in an IVR' do
    rule = { resources: %w[numbers ivr], issuer_company_id: nil, business_unit_id: nil,
             times: [{ id: 4, name: 'Comercial' }], custom_groups: [{ id: 4, name: 'Outro' }] }
    scope = { account_id: account.id, integration_id: account.telephony_integration.id, url: 'https://synthetic.example.test',
              accountcode: '41', units: { unit.id => rule } }
    with_modified_env('JRC_BRD_PUBLISH_SCOPE' => scope.to_json) do
      result = directories('numbers').fetch('directories')
      expect(result.dig('times', 'items').sole['configured']).to be(true)
      expect(result.dig('custom_groups', 'items').sole['configured']).to be(false)
      expect(directories('ivr').fetch('directories').keys).to eq(['times'])
      expect(directories('ivr', other).dig('directories', 'times', 'items').sole['configured']).to be(false)
    end
  end

  it 'reads all pages even if the extension shift list is empty, rejects duplicates and isolates a failed list' do
    allow(client).to receive(:request).with(:get, '/api/v1/admin/expediente').and_return([])
    page = { 'current_page' => 1, 'total' => 2, 'per_page' => 1, 'last_page' => 2, 'data' => [schedule] }
    last = page.merge('current_page' => 2, 'data' => [schedule.merge('id' => 7)])
    allow(client).to receive(:request).with(:get, '/api/v1/admin/times').and_return('regras' => page)
    allow(client).to receive(:request).with(:get, '/api/v1/admin/times?page=2').and_return('regras' => last)
    expect(directories.dig('directories', 'times', 'items').pluck('id')).to eq(%w[4 7])
    last['data'] = [schedule]
    result = directories.fetch('directories')
    expect(result.fetch('times')).to eq('state' => 'invalid', 'items' => [])
    expect(result.dig('custom_groups', 'state')).to eq('ok')
  end

  it 'preserves shifts when one directory is unavailable and only reads the requested catalogs' do
    allow(client).to receive(:request).with(:get, '/api/v1/admin/times').and_raise(Pabx::Error, 'FORBIDDEN')
    result = directories
    expect(result.fetch('items').sole['name']).to eq('Hours')
    expect(result.dig('directories', 'times')).to eq('state' => 'unavailable', 'items' => [])
    expect(result.dig('directories', 'custom_groups', 'state')).to eq('ok')
    expect(directories('audio')).not_to have_key('directories')
  end

  it 'rejects missing and nested foreign account codes' do
    schedule.delete('accountcode')
    expect(directories['state']).to eq('mismatch')
    schedule['accountcode'] = 41
    custom['nested'] = { 'accountcode' => 42 }
    expect(directories['state']).to eq('mismatch')
  end
end
