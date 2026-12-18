require 'rails_helper'

RSpec.describe 'Call Center configuration origins in the native Central', :approval_core, type: :request do
  let(:scope) { approval_scope }
  let(:account) { scope.fetch(:account) }
  let(:actor) do
    approval_actor(scope, permissions: JrcApprovals::Authorization::PERMISSIONS +
      %w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_audit jrc_contact_center_approve])
  end
  let(:headers) { actor.user.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/approvals" }
  let(:unit) do
    JrcContactCenter::Unit.create!(account: account, code: 'SYNTHETIC', name: 'SYNTHETIC approved unit', kind: 'sac',
                                   settings: { issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id })
  end

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    JrcContactCenter::AccessGrant.create!(account: account, account_user: actor, eligible: true)
  end

  it 'adds only the registered configuration origin contracts to the native catalog' do
    get "#{base}/catalogs", headers: headers, params: { issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id }
    expect(response).to have_http_status(:ok)
    keys = response.parsed_body.pluck('key')
    expect(keys).to include(*JrcContactCenter::ConfigurationApprovalCatalog.keys)
    expect(keys.count('contact_center.unit_configuration')).to eq(1)
  end

  it 'lists the existing authorized unit through the same native resource picker contract' do
    unit
    get "#{base}/resources", headers: headers, params: { key: 'contact_center.unit_configuration' }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(unit.name)
    expect(response.body).not_to include('audited_changes', 'settings', 'recording_reference')
  end

  it 'does not list a unit from a different account' do
    other = JrcContactCenter::Unit.create!(account: create(:account), code: 'OTHER', name: 'SYNTHETIC private foreign unit', kind: 'sac')
    unit
    get "#{base}/resources", headers: headers, params: { key: 'contact_center.unit_configuration' }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(other.name)
    expect(response.body).to include(unit.name)
  end

  it 'does not expose an unmapped unit as a requestable organizational resource' do
    unit.update!(settings: {})
    get "#{base}/resources", headers: headers, params: { key: 'contact_center.unit_configuration' }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(unit.name)
  end

  it 'withdraws resources after current audit permission is revoked' do
    unit
    actor.custom_role.update!(permissions: actor.custom_role.permissions - ['jrc_contact_center_audit'])
    get "#{base}/resources", headers: headers, params: { key: 'contact_center.unit_configuration' }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(unit.name)
  end

  it 'does not advertise the Call Center contracts when that feature is disabled' do
    account.disable_features!('jrc_contact_center')
    get "#{base}/catalogs", headers: headers, params: { issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.pluck('key')).not_to include(*JrcContactCenter::ConfigurationApprovalCatalog.keys)
  end
end
