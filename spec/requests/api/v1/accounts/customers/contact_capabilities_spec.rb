require 'rails_helper'

RSpec.describe 'Canonical contact capabilities without aggregate content', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:company) { account.master_companies.create!(name: 'SYNTHETIC contact company') }
  let(:contact) { create(:contact, account: account, company_id: company.id) }
  let(:root) { "/api/v1/accounts/#{account.id}/customers/contacts" }
  let(:view) { { view: 'capabilities' } }

  before { account.enable_features!('jrc_customer_master', 'jrc_crm', 'jrc_service_desk', 'jrc_projects') }

  it 'returns only native capability booleans without constructing or querying the aggregate summary' do
    allow(JrcCustomers::Customer360).to receive(:new).and_raise(ActiveRecord::QueryCanceled, 'SYNTHETIC private aggregate failure')

    get "#{root}/#{contact.id}/overview", headers: headers, params: view

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('capabilities' => { 'conversations' => true, 'crm' => true, 'service_desk' => true, 'projects' => true })
    expect(JrcCustomers::Customer360).not_to have_received(:new)
    expect(response.headers['Cache-Control']).to include('no-store')
  end

  it 'rechecks the native feature state on every read without stale capabilities or invented counters' do
    get "#{root}/#{contact.id}/overview", headers: headers, params: view
    expect(response.parsed_body.dig('capabilities', 'crm')).to be(true)

    account.disable_features!('jrc_crm', 'jrc_service_desk')
    get "#{root}/#{contact.id}/overview", headers: headers, params: view

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('capabilities' => { 'conversations' => true, 'crm' => false, 'service_desk' => false, 'projects' => true })
  end

  it 'uses the current native custom role and ignores capability or actor values supplied by the client' do
    role = create(:custom_role, account: account, permissions: %w[contact_manage jrc_crm])
    member.update!(role: :agent, custom_role: role, jrc_projects_enabled: true)
    untrusted = view.merge(user_id: 0, unit_id: 0, capabilities: { crm: true, service_desk: true, projects: true })

    get "#{root}/#{contact.id}/overview", headers: headers, params: untrusted

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('capabilities' => { 'conversations' => true, 'crm' => true, 'service_desk' => false, 'projects' => false })
  end

  it 'retains directory authorization after the native role loses contact access' do
    get "#{root}/#{contact.id}/overview", headers: headers, params: view
    expect(response).to have_http_status(:ok)
    role = create(:custom_role, account: account, permissions: %w[jrc_crm])
    member.update!(role: :agent, custom_role: role)

    get "#{root}/#{contact.id}/overview", headers: headers, params: view

    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('capabilities')
  end

  it 'requires authentication and an actual membership in the requested account' do
    get "#{root}/#{contact.id}/overview", params: view
    expect(response).to have_http_status(:unauthorized)
    foreign = create(:user, account: create(:account), role: :administrator)

    get "#{root}/#{contact.id}/overview", headers: foreign.create_new_auth_token, params: view

    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('capabilities')
  end

  it 'keeps foreign contacts concealed instead of returning account-wide capabilities for their identifiers' do
    foreign = create(:contact, account: create(:account))

    get "#{root}/#{foreign.id}/overview", headers: headers, params: view

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).not_to have_key('capabilities')
  end

  it 'keeps the native corporate directory filter ahead of the capability projection' do
    allowed = account.master_companies.create!(name: 'SYNTHETIC allowed operator', relationship_type: 'internal')
    hidden = account.master_companies.create!(name: 'SYNTHETIC hidden operator', relationship_type: 'internal')
    unit = account.jrc_crm_business_units.create!(name: 'SYNTHETIC allowed unit', code: 'CAP-A', company_id: allowed.id)
    account.jrc_crm_business_units.create!(name: 'SYNTHETIC hidden unit', code: 'CAP-B', company_id: hidden.id)
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: allowed, business_unit: unit,
                                                active: true, structure_managed: true)
    allowed_contact = create(:contact, account: account, company_id: allowed.id)
    hidden_contact = create(:contact, account: account, company_id: hidden.id)

    get "#{root}/#{allowed_contact.id}/overview", headers: headers, params: view
    expect(response).to have_http_status(:ok)

    get "#{root}/#{hidden_contact.id}/overview", headers: headers, params: view.merge(unit_id: unit.id, company_id: allowed.id)

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).not_to have_key('capabilities')
  end

  it 'does not turn a native authorization exception into a source-unavailable or empty successful response' do
    visibility = instance_double(JrcCustomers::Visibility)
    allow(JrcCustomers::Visibility).to receive(:new).and_return(visibility)
    allow(visibility).to receive(:crm?).and_raise(Pundit::NotAuthorizedError)

    get "#{root}/#{contact.id}/overview", headers: headers, params: view

    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('capabilities')
  end

  it 'preserves the legacy complete overview when the capability view was not requested' do
    overview = { contacts: 1, conversations_open: 2, capabilities: { crm: true }, opportunities: 3 }
    aggregate = instance_double(JrcCustomers::Customer360, overview: overview)
    allow(JrcCustomers::Customer360).to receive(:new).and_return(aggregate)

    get "#{root}/#{contact.id}/overview", headers: headers

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq(overview.deep_stringify_keys)
  end
end
