# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Backoffice operational access for agents', type: :request do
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

    member.update!(backoffice_operational_access: true)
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

    member.update!(backoffice_operational_access: false)
    get "#{url}/#{operation.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(operation.reload.owner).to eq(admin)
    expect(member.reload).to be_agent
  end

  it 'allows authorized operational edits but rejects a commercial approval' do
    member.update!(backoffice_operational_access: true)
    path = "#{url}/#{operation.id}"
    patch path, params: { backoffice_request: { title: 'Editada por agente', owner_id: agent.id } }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(operation.reload).to have_attributes(owner_id: agent.id, title: 'Editada por agente')
    expect(account.jrc_crm_audit_events.where(resource_id: operation.id, actor_id: agent.id, event_type: 'backoffice_updated')).to exist

    operation.update!(owner: admin)
    post "#{path}/decide_order", params: { decision: 'approved' }, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(operation.reload.owner).to eq(admin)
    expect(order.reload.status).to eq('approved')
  end

  it 'cannot use a grant in one account to open requests from a different account' do
    member.update!(backoffice_operational_access: true)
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

  it 'advances and confirms an eligible legacy operation without transferring responsibility' do
    member.update!(backoffice_operational_access: true)
    operation.update!(workflow_version: 1, stage: 'request')
    path = "#{url}/#{operation.id}"
    post "#{path}/advance", headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(operation.reload.stage).to eq('analysis')

    operation.update!(stage: 'provisioning')
    post "#{path}/confirm_provisioning", params: { mode: 'external' }, headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    post "#{path}/confirm_provisioning", params: { mode: 'manual' }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(operation.reload.metadata).to include('provisioning_confirmed_by_id' => agent.id)
    expect(operation.owner).to eq(admin)
  end

  it 'registers and resolves issues and reviews documents without taking ownership' do
    member.update!(backoffice_operational_access: true)
    path = "#{url}/#{operation.id}"
    post "#{path}/issues", params: { description: 'Pendência operacional', blocking: false }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    issue = operation.reload.metadata.fetch('issues').sole
    expect(issue).to include('created_by_id' => agent.id, 'responsible_id' => admin.id)
    post "#{path}/resolve_issue", params: { issue_id: issue.fetch('id'), reason: 'Conferido' }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(operation.reload.metadata.fetch('issues').sole).to include('status' => 'resolved', 'resolved_by_id' => agent.id)

    Tempfile.create(%w[document .txt]) do |file|
      file.write('Documento sintético')
      file.flush
      upload = Rack::Test::UploadedFile.new(file.path, 'text/plain')
      post "#{path}/documents", params: { files: [upload] }, headers: headers
      expect(response).to have_http_status(:created)
    end
    attachment = operation.reload.documents.attachments.sole
    post "#{path}/document_status", params: { attachment_id: attachment.id, status: 'validating' }, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(operation.reload.metadata.fetch('document_statuses').fetch(attachment.id.to_s)).to eq('validating')
    expect(operation.owner).to eq(admin)
  end

  it 'lets administrators configure the individual membership without promoting the agent' do
    path = "/api/v1/accounts/#{account.id}/agents/#{agent.id}"
    patch path, params: { backoffice_operational_access: true }, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(member.reload).not_to be_backoffice_operational_access

    patch path, params: { backoffice_operational_access: true }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('backoffice_operational_access' => true, 'role' => 'agent')
    expect(member.reload).to be_backoffice_operational_access
    expect(Audited::Audit.where(auditable: member, associated: account, user: admin, comment: 'backoffice_operational_access')).to exist
  end
end
