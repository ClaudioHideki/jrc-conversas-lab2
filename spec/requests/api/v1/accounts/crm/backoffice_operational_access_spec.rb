# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Shared Backoffice visibility for agents', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:member) { account.account_users.find_by!(user: agent) }
  let(:headers) { agent.create_new_auth_token }
  let(:crm) { "/api/v1/accounts/#{account.id}/crm" }
  let(:url) { "#{crm}/backoffice_requests" }
  let(:issuer) { account.master_companies.create!(name: 'Operadora A', relationship_type: 'internal') }
  let(:unit) { account.jrc_crm_business_units.create!(name: 'Unidade A', code: 'a', company_id: issuer.id) }
  let(:other_issuer) { account.master_companies.create!(name: 'Operadora B', relationship_type: 'internal') }
  let(:other_unit) { account.jrc_crm_business_units.create!(name: 'Unidade B', code: 'b', company_id: other_issuer.id) }
  let(:order) { account.jrc_crm_sales_orders.create!(owner: admin, business_unit: unit, status: 'approved') }
  let(:operation) do
    account.jrc_crm_backoffice_requests.create!(owner: admin, requested_by: admin, sales_order: order,
      business_unit: unit, title: 'Solicitação de teste', request_kind: 'change', stage: 'analysis')
  end

  before do
    account.enable_features!('jrc_crm')
    member
    JrcCrm::UserBusinessUnit.create!(account: account, user: agent, business_unit: unit, scope: 'BUSINESS_UNIT', structure_managed: true)
  end

  it 'scopes other owners, current and later records, orders, indicators and revocation to Backoffice' do
    operation
    outside_order = account.jrc_crm_sales_orders.create!(owner: admin, business_unit: other_unit, status: 'approved')
    outside = account.jrc_crm_backoffice_requests.create!(owner: admin, requested_by: admin, sales_order: outside_order,
      business_unit: other_unit, title: 'Fora da cobertura', request_kind: 'change', stage: 'analysis')
    get "#{url}/#{operation.id}", headers: headers
    expect(response).to have_http_status(:not_found)

    member.update!(backoffice_shared_visibility: true)
    subsequent = account.jrc_crm_backoffice_requests.create!(owner: admin, requested_by: admin, sales_order: order,
      business_unit: unit, title: 'Criada depois da autorização', request_kind: 'change', stage: 'analysis')
    get "#{url}/workspace", params: { view: 'overview' }, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data').pluck('id')).to match_array([operation.id, subsequent.id])
    expect(response.parsed_body.fetch('summary')).to include('total' => 2)
    get "#{url}/summary", headers: headers
    expect(response.parsed_body.fetch('total')).to eq(2)
    get "#{url}/#{outside.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    get "#{crm}/backoffice_orders", headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.pluck('id')).to eq([order.id])
    get "#{crm}/sales_orders/#{order.id}", headers: headers
    expect(response).to have_http_status(:not_found)

    member.update!(backoffice_shared_visibility: false)
    get "#{url}/#{operation.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(operation.reload.owner).to eq(admin)
    expect(member.reload).to be_agent
  end

  it 'shows shared details and rejects mutations on requests owned by another agent' do
    member.update!(backoffice_shared_visibility: true)
    path = "#{url}/#{operation.id}"
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('shared_read_only' => true)

    patch path, params: { backoffice_request: { title: 'Negado', owner_id: agent.id } }, headers: headers, as: :json
    expect(response).to have_http_status(:not_found)
    %w[advance documents document_status issues resolve_issue confirm_provisioning reopen decide_order].each do |action|
      post "#{path}/#{action}", headers: headers, as: :json
      expect(response).to have_http_status(:not_found), action
    end
    expect(operation.reload).to have_attributes(owner_id: admin.id, title: 'Solicitação de teste', stage: 'analysis')
    expect(order.reload.status).to eq('approved')
  end

  it 'cannot use a grant in one account to open requests from a different account' do
    member.update!(backoffice_shared_visibility: true)
    foreign = create(:account)
    foreign.enable_features!('jrc_crm')
    create(:account_user, account: foreign, user: agent, role: :agent)
    foreign_owner = create(:user, account: foreign, role: :administrator)
    foreign_order = foreign.jrc_crm_sales_orders.create!(owner: foreign_owner, status: 'approved')
    foreign_request = foreign.jrc_crm_backoffice_requests.create!(owner: foreign_owner, requested_by: foreign_owner,
      sales_order: foreign_order, title: 'Outra conta', request_kind: 'change', stage: 'analysis')

    get "#{url}/#{foreign_request.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    get "/api/v1/accounts/#{foreign.id}/crm/backoffice_requests/#{foreign_request.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'lets administrators configure the individual membership without promoting the agent' do
    path = "/api/v1/accounts/#{account.id}/agents/#{agent.id}"
    patch path, params: { backoffice_shared_visibility: true }, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(member.reload).not_to be_backoffice_shared_visibility

    patch path, params: { backoffice_shared_visibility: true }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('backoffice_shared_visibility' => true, 'role' => 'agent')
    expect(member.reload).to be_backoffice_shared_visibility
    expect(Audited::Audit.where(auditable: member, associated: account, user: admin, comment: 'backoffice_shared_visibility')).to exist
  end
end
