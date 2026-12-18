require 'rails_helper'

RSpec.describe 'Explicit Call Center team queue links', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account, role: :administrator) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:role) { create(:custom_role, account: account, permissions: JrcContactCenter::ModulePolicy::PERMISSIONS) }
  let(:headers) { actor.create_new_auth_token }
  let(:team) { create(:team, account: account) }
  let(:company) { account.master_companies.create!(name: 'SYNTHETIC issuer', relationship_type: 'internal') }
  let(:business_unit) { account.jrc_crm_business_units.create!(name: 'SYNTHETIC branch', code: 'BRANCH', operating_company: company) }
  let(:unit) do
    JrcContactCenter::Unit.create!(account: account, code: 'LOCAL', name: 'SYNTHETIC unit', kind: 'sac',
                                   settings: { issuer_company_id: company.id, business_unit_id: business_unit.id })
  end
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'QUEUE', name: 'SYNTHETIC queue') }
  let(:endpoint) { "/api/v1/accounts/#{account.id}/jrc_contact_center/team_queue_links/#{team.id}" }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    member.update!(custom_role: role)
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'GROUP', structure_managed: true)
    account.jrc_crm_team_scopes.create!(team: team, scope: 'BUSINESS_UNIT', business_unit: business_unit)
    queue
  end

  def create_unrelated_link_audit
    other = create(:account)
    other.enable_features!('jrc_contact_center', 'audit_logs')
    unit = JrcContactCenter::Unit.create!(account: other, code: 'UNRELATED', name: 'SYNTHETIC unrelated unit', kind: 'sac')
    queue = JrcContactCenter::Queue.create!(account: other, unit: unit, code: 'UNRELATED', name: 'SYNTHETIC unrelated queue')
    team = create(:team, account: other)
    JrcCrm::TeamScope.create!(account: other, team: team, scope: 'GROUP')
    link = JrcContactCenter::TeamQueueLink.create!(account: other, team: team, queue: queue)
    Audited.audit_class.where(auditable: link, action: 'create').sole
  end

  it 'reads empty explicit links without inferring them from a shared agent or issuing commands' do
    team.add_members([actor.id])
    JrcContactCenter::QueueMembership.create!(account: account, account_user: member, queue: queue)
    get endpoint, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('id' => team.id.to_s, 'queues' => [])
    expect(response.headers['Cache-Control']).to eq('no-store')
    expect(JrcContactCenter::TeamQueueLink.where(team: team)).to be_empty
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'saves an explicit association with audit and no membership, supervision or permission effects' do
    create_unrelated_link_audit
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    counts = [TeamMember.count, JrcContactCenter::QueueMembership.count, JrcContactCenter::TeamSupervision.count,
              JrcContactCenter::AccessGrant.count, JrcContactCenter::Command.count]
    patch endpoint, headers: headers, params: { queue_ids: [queue.id.to_s], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('item', 'queues').sole).to include('id' => queue.id.to_s, 'eligible' => true)
    expect([TeamMember.count, JrcContactCenter::QueueMembership.count, JrcContactCenter::TeamSupervision.count,
            JrcContactCenter::AccessGrant.count, JrcContactCenter::Command.count]).to eq(counts)
    expect { Audited.audit_class.where(auditable_type: 'JrcContactCenter::TeamQueueLink', action: 'create').sole }
      .to raise_error(ActiveRecord::SoleRecordExceeded)
    audit = Audited.audit_class.where(associated: account, auditable_type: 'JrcContactCenter::TeamQueueLink', action: 'create').sole
    expect(audit.user_id).to eq(actor.id)
    expect(audit.audited_changes.dig('cc_scope', 'after')).to include('account_id' => account.id.to_s, 'queue_id' => queue.id.to_s)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/administration/teams", headers: headers
    expect(response.parsed_body.fetch('items').sole).to include('linked_queue_count' => 1)
  end

  it 'preserves row identity and avoids another audit for a reviewed same-value save' do
    link = JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queue)
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    audits = Audited.audit_class.where(auditable_type: link.class.name).count
    patch endpoint, headers: headers, params: { queue_ids: [queue.id.to_s], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:ok)
    expect(JrcContactCenter::TeamQueueLink.where(team: team).sole.id).to eq(link.id)
    expect(Audited.audit_class.where(auditable_type: link.class.name).count).to eq(audits)
  end

  it 'rejects missing and stale revisions without replacing the current links' do
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    patch endpoint, headers: headers, params: { queue_ids: [queue.id.to_s] }, as: :json
    expect(response).to have_http_status(:precondition_required)
    JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queue)
    patch endpoint, headers: headers, params: { queue_ids: [], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::TeamQueueLink.where(team: team).sole.queue_id).to eq(queue.id)
  end

  it 'revalidates actor rights and corporate coverage after an earlier successful read' do
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    role.update!(permissions: ['jrc_contact_center_view'])
    patch endpoint, headers: headers, params: { queue_ids: [queue.id.to_s], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:unauthorized)
    role.update!(permissions: JrcContactCenter::ModulePolicy::PERMISSIONS)
    account.jrc_crm_user_business_units.find_by!(user: actor, scope: 'GROUP').update!(active: false)
    get endpoint, headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(JrcContactCenter::TeamQueueLink.where(team: team)).to be_empty
  end

  it 'requires another review when an unlinked candidate changes after the displayed source was read' do
    queue
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    queue.update!(name: 'SYNTHETIC changed candidate')
    audits = Audited.audit_class.where(auditable_type: 'JrcContactCenter::TeamQueueLink').count
    patch endpoint, headers: headers, params: { queue_ids: [queue.id.to_s], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::TeamQueueLink.where(team: team)).to be_empty
    expect(Audited.audit_class.where(auditable_type: 'JrcContactCenter::TeamQueueLink').count).to eq(audits)
  end

  it 'rejects a foreign team and queue even for the account administrator' do
    foreign = create(:team)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/team_queue_links/#{foreign.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    other_unit = JrcContactCenter::Unit.create!(account: foreign.account, code: 'OTHER', name: 'SYNTHETIC other', kind: 'sac')
    other_queue = JrcContactCenter::Queue.create!(account: foreign.account, unit: other_unit, code: 'OTHER', name: 'SYNTHETIC other')
    patch endpoint, headers: headers, params: { queue_ids: [other_queue.id.to_s], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(JrcContactCenter::TeamQueueLink.where(team: team)).to be_empty
  end

  it 'does not transfer administrator group coverage to an incompatible team' do
    other_company = account.master_companies.create!(name: 'SYNTHETIC other issuer', relationship_type: 'internal')
    other_unit = JrcContactCenter::Unit.create!(account: account, code: 'OTHER', name: 'SYNTHETIC other', kind: 'sac',
                                                settings: { issuer_company_id: other_company.id })
    other_queue = JrcContactCenter::Queue.create!(account: account, unit: other_unit, code: 'OTHER', name: 'SYNTHETIC other')
    get "#{endpoint}/candidates", headers: headers
    expect(response.parsed_body.fetch('items').find { |item| item['id'] == other_queue.id.to_s })
      .to include('eligible' => false, 'reason' => 'incompatible_scope')
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    patch endpoint, headers: headers, params: { queue_ids: [other_queue.id.to_s], expected_revision: revision }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(JrcContactCenter::TeamQueueLink.where(team: team)).to be_empty
  end

  it 'refuses additions to inactive queues and allows explicit removal after deactivation' do
    link = JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queue)
    queue.update!(status: 'inactive')
    get endpoint, headers: headers
    state = response.parsed_body.fetch('item')
    expect(state.fetch('queues').sole).to include('eligible' => false, 'reason' => 'inactive_queue')
    patch endpoint, headers: headers, params: { queue_ids: [queue.id.to_s], expected_revision: state['revision'] }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    patch endpoint, headers: headers, params: { queue_ids: [], expected_revision: state['revision'] }, as: :json
    expect(response).to have_http_status(:ok)
    expect(JrcContactCenter::TeamQueueLink.exists?(link.id)).to be(false)
    expect(Audited.audit_class.where(auditable: link, action: 'destroy')).to exist
  end

  it 'rejects duplicate, malformed, unexpected and oversized selections before mutation' do
    get endpoint, headers: headers
    revision = response.parsed_body.dig('item', 'revision')
    [[queue.id, queue.id.to_s], [0], [1.5], ['01'], ['9223372036854775808'], {}, (1..129).to_a].each do |ids|
      patch endpoint, headers: headers, params: { queue_ids: ids, expected_revision: revision }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
    patch endpoint, headers: headers, params: { queue_ids: [], expected_revision: revision, participates: true }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(JrcContactCenter::TeamQueueLink.where(team: team)).to be_empty
  end

  it 'rolls back all removals and their audits when saving a replacement fails' do
    link = JrcContactCenter::TeamQueueLink.create!(account: account, team: team, queue: queue)
    replacement = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SECOND', name: 'SYNTHETIC second')
    context = { account: account, user: actor, account_user: member }
    service = JrcContactCenter::TeamQueueLinks.new(context: context)
    revision = service.present(team).fetch(:revision)
    audits = Audited.audit_class.where(auditable_type: link.class.name).count
    allow(JrcContactCenter::TeamQueueLink).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, 'SYNTHETIC persistence failure')
    expect { service.update!(id: team.id, queue_ids: [replacement.id.to_s], expected: revision) }.to raise_error(ActiveRecord::StatementInvalid)
    expect(JrcContactCenter::TeamQueueLink.where(team: team).sole.id).to eq(link.id)
    expect(Audited.audit_class.where(auditable_type: link.class.name).count).to eq(audits)
  end
end
