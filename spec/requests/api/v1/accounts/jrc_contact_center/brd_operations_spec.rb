require 'rails_helper'

RSpec.describe 'Control Desk scoped bRd operations', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:role) { create(:custom_role, account: account, permissions: grants) }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/brd_operations" }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Synthetic', code: 'SYN') }
  let(:other) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Other', code: 'OTH') }
  let(:client) { instance_double(Pabx::Client) }
  let(:settings) { { 'enabled' => true, 'expected_tenant' => '41', 'base_url' => 'https://synthetic.example.test' } }
  let(:integration) do
    create(:telephony_integration, account: account, pabx_settings: settings, pabx_username: 'synthetic', pabx_password: SecureRandom.hex)
  end
  let(:rule) do
    { issuer_company_id: nil, business_unit_id: nil, resources: %w[operations], operators: [actor.id],
      read_operations: %w[C013 A003], write_operations: %w[C070 C084], targets: { 'C084' => [3] } }
  end
  let(:contract) do
    { account_id: account.id, integration_id: integration.id, accountcode: '41', url: settings['base_url'],
      units: { unit.id.to_s => rule } }
  end
  let(:dashboard) { { 'status' => 'ok', 'filters' => { 'accountcode' => 41 } } }

  around do |example|
    with_modified_env('JRC_BRD_READ_ACCOUNT_ID' => account.id.to_s, 'JRC_BRD_PUBLISH_SCOPE' => contract.to_json) { example.run }
  end

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles')
    member.update!(custom_role: role)
    allow(Pabx::Client).to receive(:new).and_return(client)
    allow(client).to receive(:with_publication_session).and_yield
    allow(client).to receive(:with_verified_session).and_yield
    allow(client).to receive(:request).with(:get, '/api/v1/admin/dashboard-extension').and_return(dashboard)
  end

  def grants
    %w[jrc_contact_center_view jrc_contact_center_administer jrc_contact_center_publish]
  end

  def run_operation(operation, input, extra = {})
    post base, headers: headers, params: { unit_id: unit.id, operation: operation, brd_input: input }.merge(extra), as: :json
  end

  it 'filters the full bRd input and proof without shadowing the separate manager review filter' do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    params = { 'brd_input' => { 'numero' => 'sample' }, 'confirmation' => { 'nonce' => 'sample' },
               'manager_confirmation' => { 'review_token' => 'sample' } }
    params.merge!('password' => 'sample', 'operator_session' => 'sample', 'two_factor_code' => 'sample')
    result = filter.filter(params)
    expect(result.values_at('brd_input', 'confirmation')).to eq(['[FILTERED]', '[FILTERED]'])
    expect(result.dig('manager_confirmation', 'review_token')).to eq('[FILTERED]')
    expect(result.to_json).not_to include('sample')
  end

  it 'hides operator tools, denies unassigned units and enforces target scope before transmission' do
    get base, headers: headers, params: { unit_id: unit.id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['actions'].pluck('id')).to match_array(%w[C013 C070 C084])
    expect(client).not_to receive(:perform_operation)
    run_operation('C084', id: 7, web: 'S', webrtc: 'normal')
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body.fetch('error')).to eq('You are not authorized to do this action')
    run_operation('C013', {}, unit_id: other.id)
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body.fetch('error')).to eq('You are not authorized to do this action')
  end

  context 'with delegated operator access' do
    let(:rule) do
      super().merge(operator_ids: [actor.id], operator_delegations: { actor.id.to_s => %w[A054 A055] },
                    read_operations: %w[C013 A054 A112], write_operations: %w[C070 A055], targets: { 'A054' => [41] })
    end

    around do |example|
      with_modified_env('JRC_BRD_OPERATOR_URL' => settings['base_url'], 'JRC_BRD_OPERATOR_ID' => '90',
                        'JRC_BRD_OPERATOR_EMAIL' => 'service@example.test', 'JRC_BRD_OPERATOR_PASSWORD' => SecureRandom.hex) { example.run }
    end

    context 'with an individual identity' do
      let(:rule) { super().merge(operator_identities: { actor.id.to_s => 98 }) }

      it 'binds the session to the signed-in user and revokes it without a provider logout' do
        stored = {}
        password = SecureRandom.hex
        token = SecureRandom.hex
        login = { unit_id: unit.id, password: password, two_factor_code: '001234' }
        allow(Redis::Alfred).to receive(:set).and_return(true)
        allow(Redis::Alfred).to receive(:setex) { |key, data, _| stored[key] = data }
        allow(Redis::Alfred).to receive(:get) { |key| stored[key] }
        allow(Redis::Alfred).to receive(:delete) { |key| stored.delete(key) }
        personal = instance_double(Pabx::BrdOperatorClient)
        expect(Pabx::BrdOperatorClient).to receive(:new).with(integration, identity: { id: 98, email: actor.email }).and_return(personal)
        expect(personal).to receive(:authenticate!).with(password, '001234').and_return(token)
        post "#{base}/session", headers: headers, params: login, as: :json
        expect(response).to have_http_status(:ok)
        expect(response.headers['Cache-Control']).to include('no-store')
        expect(response.body).not_to include(token, password, '001234')
        handle = response.parsed_body.fetch('operator_session')
        delete "#{base}/session", headers: headers, params: { unit_id: unit.id, operator_session: handle }, as: :json
        expect(response).to have_http_status(:no_content)
        expect(stored).to be_empty
      end

      it 'never uses a shared service password for a direct request without an individual session' do
        expect(Pabx::BrdOperatorClient).not_to receive(:new)
        run_operation('A054', { id: 41 })
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body['error']).to eq('OPERATOR_SESSION_EXPIRED')
      end
    end

    it 'adds the operator card without granting native PABX settings or revealing grants' do
      expect(actor).not_to be_a(SuperAdmin)
      expect(Pabx::BrdOperatorClient).not_to receive(:new)
      get "/api/v1/accounts/#{account.id}/jrc_contact_center/administration", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('cards').pluck('key')).to include('operator')
      expect(response.parsed_body.dig('native_links', 'pabx_settings')).to be(false)
      expect(response.parsed_body.dig('operator', 'units').pluck('id')).to eq([unit.id])
      expect(response.body).not_to include('operator_delegations', 'service@example.test')
    end

    it 'preserves client tools while refusing unassigned operator commands and user-supplied grants' do
      expect(Pabx::BrdOperatorClient).not_to receive(:new)
      get base, headers: headers, params: { unit_id: unit.id }
      expect(response.parsed_body.fetch('actions').pluck('id')).to match_array(%w[C013 C070 A054 A055])
      run_operation('A112', {}, operator_delegations: { actor.id.to_s => %w[A112] })
      expect(response).to have_http_status(:unauthorized)
      run_operation('A054', { id: 42 })
      expect(response).to have_http_status(:unauthorized)
    end

    it 'withdraws the card and direct commands after revocation, retaining client access' do
      rule.delete(:operator_delegations)
      with_modified_env('JRC_BRD_PUBLISH_SCOPE' => contract.to_json) do
        get "/api/v1/accounts/#{account.id}/jrc_contact_center/administration", headers: headers
        expect(response.parsed_body.fetch('cards').pluck('key')).not_to include('operator')
        expect(response.parsed_body).not_to have_key('operator')
        get base, headers: headers, params: { unit_id: unit.id }
        expect(response.parsed_body.fetch('actions').pluck('id')).to match_array(%w[C013 C070])
        run_operation('A054', id: 41)
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  it 'uses the verified dashboard and excludes secrets in successful responses' do
    allow(client).to receive(:perform_operation).and_return([{ 'id' => 1, 'numero' => '11999991111', 'secret' => 'private-value' }])
    run_operation('C013', {})
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['rows']).to eq([{ 'id' => '1', 'numero' => '•••• 1111' }])
    expect(response.body).not_to include('private-value')
    expect(response.headers['Cache-Control']).to include('no-store')
  end

  it 'reserves a single write, rejects tampering and keeps the sensitive input out of the plan' do
    fields = { pinDesc: 'Teste', pinCode: '023411' }
    run_operation('C070', fields)
    expect(response.parsed_body['state']).to eq('review')
    proof = response.parsed_body.slice('nonce', 'expires', 'revision').merge('confirm' => true)
    expect(client).to receive(:perform_operation).once.and_return('success' => true)
    run_operation('C070', fields.merge(pinCode: '000000'), confirmation: proof)
    expect(response).to have_http_status(:conflict)
    run_operation('C070', fields, confirmation: proof)
    expect(response.parsed_body['state']).to eq('accepted')
    receipt = JrcContactCenter::PabxPublication.find(response.parsed_body.fetch('receipt_id'))
    expect(JSON.parse(receipt.plan)).to eq('operation_id' => 'C070')
    run_operation('C070', fields, confirmation: proof)
    expect(response).to have_http_status(:conflict)
  end
end
