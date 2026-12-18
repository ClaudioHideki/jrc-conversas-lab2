require 'rails_helper'

RSpec.describe 'Call Center authorized team and queue summaries', type: :request do
  let(:account) { create(:account) }
  let(:user) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: user) }
  let(:headers) { user.create_new_auth_token }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center" }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, code: 'LOCAL', name: 'SYNTHETIC local', kind: 'sac') }

  before { account.enable_features!('jrc_contact_center', 'custom_roles') }

  def role_with(permissions, native_role: :administrator)
    role = create(:custom_role, account: account, permissions: permissions)
    member.update!(role: native_role, custom_role: role)
    role
  end

  def queue_membership(queue, **attributes)
    person = create(:user, :contact_center_eligible, account: queue.account, role: :agent)
    account_user = queue.account.account_users.find_by!(user: person)
    JrcContactCenter::QueueMembership.create!(account: queue.account, queue: queue, account_user: account_user, **attributes)
  end

  context 'with native teams' do
    let(:team) { create(:team, account: account, name: 'SYNTHETIC team') }

    it 'counts the shared native roster without turning its members into queue agents or exposing supervisor metadata' do
      team.add_members([user.id])
      JrcContactCenter::TeamSupervision.create!(account: account, team: team, account_user: member, kind: 'primary')
      get "#{base}/administration/teams", params: { page: 1 }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.headers['Cache-Control']).to eq('no-store')
      row = response.parsed_body.fetch('items').sole
      expect(row).to include('id' => team.id, 'native_member_count' => 1)
      expect(row).not_to have_key('primary_supervisor')
      expect(row).not_to have_key('linked_queue_count')
      expect(JrcContactCenter::QueueMembership.where(account: account)).to be_empty
    end

    it 'reuses the independently authorized native supervision summary without enrolling the supervisor in the roster or queues' do
      role_with(%w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_administer])
      JrcContactCenter::TeamSupervision.create!(account: account, team: team, account_user: member, kind: 'primary')
      get "#{base}/administration/teams", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').sole).to include(
        'native_member_count' => 0, 'primary_supervisor' => user.name, 'additional_supervisor_count' => 0
      )
      expect(team.reload.team_members).to be_empty
      expect(JrcContactCenter::QueueMembership.where(account: account)).to be_empty
    end

    it 'does not expose roster counts or supervisor metadata to a configure-only custom profile' do
      team.add_members([user.id])
      JrcContactCenter::TeamSupervision.create!(account: account, team: team, account_user: member, kind: 'primary')
      role_with(%w[jrc_contact_center_view jrc_contact_center_configure], native_role: :agent)
      get "#{base}/administration/teams", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('can_manage')).to be(false)
      row = response.parsed_body.fetch('items').sole
      expect(row).not_to have_key('native_member_count')
      expect(row).not_to have_key('primary_supervisor')
      expect(row).not_to have_key('additional_supervisor_count')
      expect(response.parsed_body).not_to have_key('agents')
    end

    it 'keeps summary counts on their searched page and excludes another account' do
      first = create(:team, account: account, name: 'SYNTHETIC A')
      second = create(:team, account: account, name: 'SYNTHETIC B')
      first.add_members([user.id])
      create(:team, name: 'SYNTHETIC A foreign')
      get "#{base}/administration/teams", params: { q: 'SYNTHETIC', page: 1, per_page: 1 }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('meta')).to include('total' => 2, 'pages' => 2)
      expect(response.parsed_body.fetch('items').sole).to include('id' => first.id, 'native_member_count' => 1)
      get "#{base}/administration/teams", params: { q: 'SYNTHETIC', page: 2, per_page: 1 }, headers: headers
      expect(response.parsed_body.fetch('items').sole).to include('id' => second.id, 'native_member_count' => 0)
    end

    it 'withdraws both summaries on the next request when the native administrator role is revoked' do
      role_with(%w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_administer])
      team.add_members([user.id])
      get "#{base}/administration/teams", headers: headers
      expect(response.parsed_body.fetch('items').sole).to include('native_member_count' => 1, 'additional_supervisor_count' => 0)
      member.update!(role: :agent)
      get "#{base}/administration/teams", headers: headers
      expect(response).to have_http_status(:ok)
      row = response.parsed_body.fetch('items').sole
      expect(row).not_to have_key('native_member_count')
      expect(row).not_to have_key('additional_supervisor_count')
    end
  end

  context 'with configured queue assignments' do
    let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'QUEUE', name: 'SYNTHETIC queue') }

    it 'separates active participation and supervision and counts a dual role only once in each summary' do
      queue_membership(queue)
      queue_membership(queue, settings: { supervises: true })
      queue_membership(queue, role: 'supervisor', settings: { supervises: true })
      queue_membership(queue, active: false)
      get "#{base}/queues", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.headers['Cache-Control']).to eq('no-store')
      expect(response.parsed_body.fetch('items').sole).to include('local_participation_count' => 2, 'local_supervision_count' => 2)
      expect(queue.reload.memberships.count).to eq(4)
      expect(TeamMember.where(team_id: account.teams.select(:id))).to be_empty
    end

    it 'uses current assignment windows without interpreting a local assignment as operational eligibility' do
      travel_to(Time.utc(2026, 11, 30, 12)) do
        queue_membership(queue, starts_at: Time.current, ends_at: 1.hour.from_now)
        queue_membership(queue, ends_at: Time.current)
        queue_membership(queue, starts_at: 1.second.from_now)
        current = queue_membership(queue)
        JrcContactCenter::AccessGrant.find_by!(account_user: current.account_user).update!(eligible: false)
        get "#{base}/queues/#{queue.id}", headers: headers
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.fetch('item')).to include('local_participation_count' => 2, 'local_supervision_count' => 0)
        expect(response.parsed_body.fetch('item')).not_to have_key('eligible_agent_count')
        expect(JrcContactCenter::ConfiguredQueueEligibility.new(account: account).call(current)).to be(false)
      end
    end

    it 'omits queue aggregate fields for a view-only actor even when their own queue remains visible' do
      JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member)
      role_with(%w[jrc_contact_center_view], native_role: :agent)
      get "#{base}/queues", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').sole).not_to have_key('local_participation_count')
      get "#{base}/queues/#{queue.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('item')).not_to have_key('local_supervision_count')
    end

    it 'keeps counts with their searched queue page and returns a confirmed zero for an empty authorized queue' do
      queue_membership(queue)
      empty = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'EMPTY', name: 'SYNTHETIC empty')
      get "#{base}/queues", params: { page: 1, per_page: 1, q: 'SYNTHETIC' }, headers: headers
      expect(response.parsed_body.fetch('meta')).to include('total' => 2, 'pages' => 2)
      expect(response.parsed_body.fetch('items').sole).to include('id' => empty.id, 'local_participation_count' => 0)
      get "#{base}/queues", params: { page: 2, per_page: 1, q: 'SYNTHETIC' }, headers: headers
      expect(response.parsed_body.fetch('items').sole).to include('id' => queue.id, 'local_participation_count' => 1)
    end

    it 'withdraws queue counts after configuration authority is revoked while preserving permitted view access' do
      JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member)
      role = role_with(%w[jrc_contact_center_view jrc_contact_center_configure], native_role: :agent)
      get "#{base}/queues/#{queue.id}", headers: headers
      expect(response.parsed_body.fetch('item')).to include('local_participation_count' => 1)
      role.update!(permissions: ['jrc_contact_center_view'])
      get "#{base}/queues/#{queue.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('item')).not_to have_key('local_participation_count')
      expect(response.parsed_body.fetch('item')).not_to have_key('local_supervision_count')
    end
  end

  context 'with restricted corporate coverage' do
    let(:company) { account.master_companies.create!(name: 'SYNTHETIC issuer', relationship_type: 'internal', active: true) }
    let(:business_unit) { account.jrc_crm_business_units.create!(name: 'SYNTHETIC unit', code: 'UNIT', company_id: company.id) }

    before do
      account.jrc_crm_user_business_units.create!(
        user: user, scope: 'BUSINESS_UNIT', company: company, business_unit: business_unit, active: true, structure_managed: true
      )
    end

    it 'keeps native team roster and supervision private even for a restricted administrator with administer permission' do
      role_with(%w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_administer])
      own = create(:team, account: account)
      own.add_members([user.id])
      create(:team, account: account, name: 'SYNTHETIC private team')
      JrcContactCenter::TeamSupervision.create!(account: account, team: own, account_user: member, kind: 'primary')
      get "#{base}/administration/teams", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([own.id])
      expect(response.parsed_body.fetch('items').sole).not_to have_key('native_member_count')
      expect(response.parsed_body.fetch('items').sole).not_to have_key('primary_supervisor')
      expect(response.parsed_body.fetch('can_manage')).to be(false)
    end

    it 'counts only authorized queues and refuses another unit or account even when their IDs are supplied' do
      allowed = JrcContactCenter::Unit.create!(
        account: account, code: 'ALLOWED', name: 'SYNTHETIC allowed', kind: 'sac',
        settings: { issuer_company_id: company.id, business_unit_id: business_unit.id }
      )
      visible = JrcContactCenter::Queue.create!(account: account, unit: allowed, code: 'VISIBLE', name: 'SYNTHETIC visible')
      hidden = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'HIDDEN', name: 'SYNTHETIC hidden')
      queue_membership(visible)
      queue_membership(hidden)
      get "#{base}/queues", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').sole).to include('id' => visible.id, 'local_participation_count' => 1)
      get "#{base}/queues", params: { unit_id: unit.id }, headers: headers
      expect(response.parsed_body.fetch('items')).to be_empty
      get "#{base}/queues/#{hidden.id}", headers: headers
      expect(response).to have_http_status(:not_found)
      get "/api/v1/accounts/#{create(:account).id}/jrc_contact_center/queues", headers: headers
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
