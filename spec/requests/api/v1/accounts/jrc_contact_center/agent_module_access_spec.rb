# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Figure 11 individual module access', type: :request do
  let(:account) { create(:account, id: 1) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:member) { account.account_users.find_by!(user: agent) }
  let(:actor_link) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}" }
  let(:path) { "#{base}/jrc_contact_center/access_authorizations/users/#{member.id}" }
  let(:grant) { JrcContactCenter::AccessGrant.find_by!(account_user: actor_link) }
  let(:revision) do
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    response.parsed_body.fetch('item').fetch('revision')
  end

  before do
    account.enable_features!('jrc_contact_center', 'jrc_projects', 'jrc_crm')
    grant.update!(allowed: %w[jrc_contact_center_administer])
  end

  it 'blocks the real contacts endpoint, audits, then restores only the native agent scope' do
    other = create(:user, account: account, role: :agent)
    patch path, headers: headers, as: :json, params: { expected_revision: revision, authorization: { module_denied: ['contacts.view'] } }
    expect(response).to have_http_status(:ok)
    current = response.parsed_body.fetch('item').fetch('revision')
    expect(current).not_to eq(revision)
    expect(Audited.audit_class.where(auditable: member, user: actor, comment: 'control_desk_module_access_v1')).to exist
    get "#{base}/contacts", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    get "#{base}/contacts", headers: other.create_new_auth_token
    expect(response).to have_http_status(:ok)
    patch path, headers: headers, as: :json, params: { expected_revision: current, authorization: { module_denied: [] } }
    expect(response).to have_http_status(:ok)
    get "#{base}/contacts", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:ok)
    expect(JrcContactCenter::AccessGrant.exists?(account_user: member)).to be(false)
  end

  it 'protects the account boundary, rejects stale changes and keeps the native project role' do
    patch path, headers: headers, as: :json, params: { expected_revision: revision,
                                                      authorization: { projects_enabled: true, module_denied: %w[crm.view projects.delete] } }
    expect(response).to have_http_status(:ok)
    expect(member.reload.permissions).not_to include('jrc_crm')
    expect(member.jrc_projects_enabled?).to be(true)
    expect(member.agent?).to be(true)
    patch path, headers: headers, as: :json, params: { expected_revision: revision, authorization: { module_denied: [] } }
    expect(response).to have_http_status(:conflict)
    expect(member.reload.jrc_module_limits['denied']).to eq(%w[crm.view projects.delete])
    other = create(:account, id: 2)
    other.enable_features!('jrc_contact_center')
    foreign = create(:user, account: other, role: :agent)
    foreign_member = other.account_users.find_by!(user: foreign)
    get "#{base}/jrc_contact_center/access_authorizations/users/#{foreign_member.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'rejects forged permission names and rolls back the matrix with a forbidden publish grant' do
    patch path, headers: headers, as: :json, params: { expected_revision: revision, authorization: { module_denied: ['super_admin'] } }
    expect(response).to have_http_status(:unprocessable_entity)
    patch path, headers: headers, as: :json, params: { expected_revision: revision,
                                                      authorization: { module_denied: ['contacts.view'], allowed: %w[jrc_contact_center_publish] } }
    expect(response).to have_http_status(:unauthorized)
    expect(member.reload.jrc_module_limits).to be_empty
    expect(Audited.audit_class.where(auditable: member, comment: 'control_desk_module_access_v1')).not_to exist
  end

  it 'rejects self-delegation, agent writes and revocation of administrator scope during editing' do
    attributes = { expected_revision: revision, authorization: { module_denied: ['contacts.view'] } }
    patch path, headers: agent.create_new_auth_token, params: attributes, as: :json
    expect(response).to have_http_status(:unauthorized)
    grant.update!(allowed: [])
    patch path, headers: headers, params: attributes, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(member.reload.jrc_module_limits).to be_empty
  end

  it 'checks every module and all listed operations even for a manually constructed request' do
    access = JrcContactCenter::ModuleAccess
    access::CATALOG.each do |name, operations|
      member.jrc_module_limits = { 'denied' => ["#{name}.view"] }
      operations.each { |op| expect(access.blocked?(member, name, op)).to be(true) }
      expect(access.blocked?(actor_link, name)).to be(false)
    end
    member.jrc_module_limits = { 'denied' => %w[contacts.edit approvals.approve projects.export knowledge.publish] }
    expect { access.enforce!(member, 'api/v1/accounts/bulk_actions', 'create', 'POST', type: 'contact') }.to raise_error(Pundit::NotAuthorizedError)
    expect { access.enforce!(member, 'api/v1/accounts/articles', 'create', 'POST', article: { status: 'published' }) }.to raise_error(Pundit::NotAuthorizedError)
    expect { access.enforce!(member, 'api/v1/accounts/articles', 'create', 'POST', article: { status: 'draft' }) }.not_to raise_error
    expect { access.enforce!(member, 'api/v1/accounts/contacts', 'show', 'GET') }.not_to raise_error
    expect { access.enforce!(member, 'api/v1/accounts/contacts', 'update', 'PATCH') }.to raise_error(Pundit::NotAuthorizedError)
    expect { access.enforce!(member, 'api/v1/accounts/approvals/requests', 'decide', 'POST') }.to raise_error(Pundit::NotAuthorizedError)
    expect { access.enforce!(member, 'jrc_projects/api/v1/reports', 'export', 'GET') }.to raise_error(Pundit::NotAuthorizedError)
  end
end
