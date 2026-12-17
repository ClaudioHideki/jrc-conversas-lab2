require 'rails_helper'

RSpec.describe 'CRM lead field settings', type: :request do
  let(:account) { create(:account, custom_attributes: { 'require_lost_reason' => true }) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:other_account) { create(:account) }
  let(:url) { "/api/v1/accounts/#{account.id}/crm/lead_fields" }

  before do
    account.enable_features!('jrc_crm')
    other_account.enable_features!('jrc_crm')
  end

  it 'persists field names within the account and leaves other settings intact' do
    patch url, headers: admin.create_new_auth_token, params: { fields: [' Região ', 'Turno'] }, as: :json
    expect(response).to have_http_status(:ok)
    get url, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['fields']).to eq(%w[Região Turno])
    expect(account.reload.custom_attributes['require_lost_reason']).to be(true)
    expect(other_account.reload.custom_attributes['lead_additional_fields']).to be_nil
  end

  it 'rejects duplicate names and denies updates by an agent or another account' do
    patch url, headers: admin.create_new_auth_token, params: { fields: %w[Região REGIÃO] }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    patch url, headers: agent.create_new_auth_token, params: { fields: ['Turno'] }, as: :json
    expect(response).to have_http_status(:unauthorized)
    other_admin = create(:user, account: other_account, role: :administrator)
    patch url, headers: other_admin.create_new_auth_token, params: { fields: ['Turno'] }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(account.reload.custom_attributes['lead_additional_fields']).to be_nil
  end
end
