# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Control Desk operational profiles', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:operator) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: operator) }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Service', code: 'S1', status: 'active') }
  let(:other) { JrcContactCenter::Unit.create!(account: account, kind: 'sac', name: 'Other', code: 'S2', status: 'active') }
  let(:permissions) { %w[jrc_contact_center_view jrc_contact_center_administer jrc_contact_center_configure] }
  let(:headers) { actor.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/agent_profiles" }
  let(:attributes) do
    { account_user_id: member.id, enabled: true, participation: 'fixed', receive_calls: true, accept_transfers: false,
      voice_capacity: 1, chat_capacity: 2, skills: %w[Support], notes: 'Synthetic local note' }
  end

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles')
    role = create(:custom_role, account: account, permissions: permissions)
    account.account_users.find_by!(user: actor).update!(custom_role: role)
  end

  def save(fields = attributes)
    post base, headers: headers, params: { unit_id: unit.id, agent_profile: fields }, as: :json
  end

  def read_profile(target)
    get base, headers: headers, params: { unit_id: target.id }
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('no-store')
    response.parsed_body.fetch('items').find { |item| item['member_id'] == member.id }.fetch('profile')
  end

  it 'uses existing identities and independently versions the operational profile of each unit' do
    fields = attributes
    expect { save(fields) }.not_to change(User, :count)
    expect(response).to have_http_status(:created)
    row = read_profile(unit)
    expect(row['skills']).to eq(['Support'])
    expect(read_profile(other)).to be_nil
    audit = Audited.audit_class.find_by!(auditable: JrcContactCenter::AgentProfile.find(row['id']), action: 'create')
    expect(audit.audited_changes.to_json).not_to include('Synthetic local note')
    save
    expect(response).to have_http_status(:conflict)
    update = { unit_id: unit.id, expected_revision: row['revision'], agent_profile: fields.merge(enabled: false) }
    patch "#{base}/#{row['id']}", headers: headers, params: update, as: :json
    expect(response).to have_http_status(:ok)
    patch "#{base}/#{row['id']}", headers: headers, params: update, as: :json
    expect(response).to have_http_status(:conflict)
    patch "#{base}/#{row['id']}", headers: headers, params: update.merge(unit_id: other.id), as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'rejects credentials belonging to another user, unjoined teams, invalid skills and changes of authority' do
    sip = create(:sip_credential, account: account, user: actor, extension: '3201')
    team = create(:team, account: account)
    [{ sip_credential_id: sip.id }, { team_id: team.id }, { skills: %w[SAC sac] }, { chat_capacity: -1 }].each do |change|
      save(attributes.merge(change))
      expect(response).to have_http_status(:unprocessable_entity)
    end
    save(attributes.merge(supervises: true))
    expect(response).to have_http_status(:bad_request)
    expect(JrcContactCenter::AgentProfile.where(account: account)).to be_empty
  end

  it 'rejects members from another account and does not give agents an administrator directory' do
    foreign_account = create(:account)
    user = create(:user, account: foreign_account)
    save(attributes.merge(account_user_id: foreign_account.account_users.find_by!(user: user).id))
    expect(response).to have_http_status(:not_found)
    get base, headers: operator.create_new_auth_token, params: { unit_id: unit.id }
    expect(response).not_to have_http_status(:ok)
    expect(response.body).not_to include('Synthetic local note')
  end
end
