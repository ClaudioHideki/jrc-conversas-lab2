# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Super Admin Bemtevi configuration', type: :request do
  let(:account) { create(:account) }
  let(:issuer) { account.master_companies.create!(name: 'Issuer', relationship_type: 'internal') }
  let(:unit) { account.jrc_crm_business_units.create!(name: 'Unit', code: 'BE1', operating_company: issuer) }
  let(:base) { '/super_admin/bemtevi_integrations' }
  let(:scope) { { account_id: account.id, business_unit_id: unit.id } }
  let(:settings) { { base_url: 'https://bemtevi.example.test', token: 'synthetic-test-token', enabled: '1' } }

  it 'rejects access by an ordinary account administrator' do
    sign_in(create(:user, account: account, role: :administrator))
    expect do
      patch "#{base}/save_configuration", params: scope.merge(bemtevi: settings)
    end.not_to change(JrcBemtevi::Integration, :count)
    expect(response).to have_http_status(:redirect)
  end

  it 'saves encrypted credentials, tests the saved connection and enqueues a separate synchronization' do
    sign_in(create(:super_admin), scope: :super_admin)
    patch "#{base}/save_configuration", params: scope.merge(bemtevi: settings)
    expect(response).to have_http_status(:redirect)
    connection = JrcBemtevi::Integration.find_by!(scope)
    expect(connection.token).to eq('synthetic-test-token')
    expect(connection.ciphertext_for(:token)).not_to include('synthetic-test-token')

    allow(ViteRuby.instance).to receive(:dev_server_running?).and_return(true)
    get base, params: scope
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('synthetic-test-token')

    client = instance_double(JrcBemtevi::Client)
    allow(JrcBemtevi::Client).to receive(:new).with(connection).and_return(client)
    expect(client).to receive(:fetch).with(:plans).and_return([])
    post "#{base}/test_connection", params: scope
    expect(response).to have_http_status(:redirect)
    expect(connection.reload.sync_state).to eq('idle')

    expect do
      post "#{base}/synchronize", params: scope
    end.to have_enqueued_job(JrcBemtevi::SynchronizeJob).with(connection.id, anything)
    expect(connection.reload.sync_state).to eq('queued')
  end

  it 'lists and configures the existing Service Desk unit when the account has no corporate units' do
    account.enable_features!('jrc_service_desk')
    operator = JrcServiceDesk::OperatorCompany.create!(account: account, code: 'OP', name: 'Operator')
    service_desk_unit = JrcServiceDesk::Unit.create!(account: account, operator_company: operator, code: 'SD', name: 'Support unit')
    native_scope = { account_id: account.id, service_desk_unit_id: service_desk_unit.id }
    sign_in(create(:super_admin), scope: :super_admin)
    allow(ViteRuby.instance).to receive(:dev_server_running?).and_return(true)

    get base, params: native_scope
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Operator / Support unit')

    patch "#{base}/save_configuration", params: native_scope.merge(bemtevi: settings)
    expect(response).to have_http_status(:redirect)
    integration = JrcBemtevi::Integration.find_by!(native_scope)
    expect(integration).to be_eligible
    expect(integration.business_unit).to be_nil
  end
end
