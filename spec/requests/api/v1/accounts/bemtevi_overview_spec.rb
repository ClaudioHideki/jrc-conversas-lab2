# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Bemtevi data in company overview', type: :request do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account, role: :agent) }
  let(:issuer) { account.master_companies.create!(name: 'Issuer', relationship_type: 'internal') }
  let(:unit) { account.jrc_crm_business_units.create!(name: 'Unit', code: 'BE1', operating_company: issuer) }
  let(:company) { account.master_companies.create!(name: 'Customer', tax_id: '04.252.011/0001-10', relationship_type: 'customer') }
  let(:url) { "/api/v1/accounts/#{account.id}/customers/companies/#{company.id}/overview" }
  let(:headers) { user.create_new_auth_token }

  before do
    account.enable_features!('jrc_customer_master', 'jrc_operator')
    role = create(:custom_role, account: account, permissions: %w[contact_manage jrc_operator_read])
    account.account_users.find_by!(user: user).update!(custom_role: role)
    @coverage = JrcCrm::UserBusinessUnit.create!(account: account, user: user, company: issuer, business_unit: unit,
                                                scope: 'BUSINESS_UNIT', structure_managed: true, active: true)
    integration = JrcBemtevi::Integration.create!(
      account: account, business_unit: unit, base_url: 'https://bemtevi.example.test', token: 'synthetic-test-token',
      enabled: true, synced_at: 1.hour.ago, sync_state: 'failed', sync_error: 'unavailable'
    )
    integration.customers.create!(company: company, customer_code: '42', cnpj: company.tax_id, link_state: 'linked',
                                  run_id: SecureRandom.uuid, details: { name: 'Synthetic subscriber', bills: [], plans: [] })
  end

  it 'shows a stale last valid snapshot only in the covered unit' do
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to eq('no-store')
    expect(response.parsed_body.fetch('bemtevi')).to contain_exactly(
      include('customer_code' => '42', 'link_state' => 'linked', 'stale' => true, 'sync_state' => 'failed')
    )
    expect(response.body).not_to include('synthetic-test-token')

    @coverage.update!(active: false)
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).not_to have_key('bemtevi')
  end

  it 'does not project the snapshot to an account-directory user without the ERP read grant' do
    user.account_users.find_by!(account: account).custom_role.update!(permissions: %w[contact_manage])
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).not_to have_key('bemtevi')
  end
end
