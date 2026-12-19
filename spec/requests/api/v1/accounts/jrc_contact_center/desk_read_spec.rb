# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Control Desk scoped administrative reading', type: :request do
  let(:account) { create(:account, id: 1) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: admin) }
  let(:headers) { admin.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center" }

  before { account.enable_features!('jrc_contact_center') }

  it 'opens the local directories for a new administrator without granting any operational rights' do
    get "#{base}/administration", headers: headers
    expect(response).to have_http_status(:ok)
    data = response.parsed_body
    expect(data.fetch('cards').pluck('key')).to match_array(JrcContactCenter::Administration::CARDS.keys)
    expect(data.fetch('capabilities')).to be_empty
    expect(data.dig('native_links', 'access_editor')).to be(false)
    expect(data.dig('native_links', 'access_reader')).to eq('account')
    %w[numbers extensions queues ivr hours audio pauses closures distribution recordings pabx general integrations].each do |key|
      get "#{base}/administration/#{key}", headers: headers, params: { page: 1 }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to be_an(Array)
      expect(response.headers['Cache-Control']).to include('no-store')
    end
    expect(JrcContactCenter::AccessGrant.exists?(account_user: member)).to be(false)
  end

  it 'never promotes a directory read to a delegation or audit grant' do
    path = "#{base}/access_authorizations/users/#{member.id}"
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    revision = response.parsed_body.fetch('item').fetch('revision')
    attributes = { authorization: { eligible: true, allowed: ['jrc_contact_center_administer'] }, expected_revision: revision }
    patch path, params: attributes, headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(JrcContactCenter::AccessGrant.exists?(account_user: member)).to be(false)
    %w[audit events teams].each do |key|
      get "#{base}/administration/#{key}", headers: headers
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it 'limits the projection to this account and drops private settings' do
    other = create(:account, id: 2)
    unit = JrcContactCenter::Unit.create!(account: account, code: 'U1', name: 'Local', kind: 'sac')
    JrcContactCenter::Unit.create!(account: other, code: 'U2', name: 'Other', kind: 'sac')
    get "#{base}/administration/general", headers: headers
    expect(response.parsed_body.fetch('items')).to eq([unit.slice('id', 'name', 'code', 'status')])
    get "#{base}/administration/recordings", headers: headers
    expect(response.parsed_body.fetch('items')).to eq([unit.slice('id', 'name', 'code').merge('policy_draft' => false)])
    get "#{base}/recordings", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'withdraws the special read path on demotion and does not extend it to another account' do
    other = create(:account, id: 2)
    other.enable_features!('jrc_contact_center')
    agent = create(:user, account: other, role: :administrator)
    get "/api/v1/accounts/#{other.id}/jrc_contact_center/administration", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    member.update!(role: :agent)
    get "#{base}/administration", headers: headers
    expect(response).to have_http_status(:unauthorized)
    get "#{base}/access_authorizations/users", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end
end
