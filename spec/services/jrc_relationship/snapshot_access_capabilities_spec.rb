require 'rails_helper'

RSpec.describe JrcRelationship::SnapshotAccess do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account, role: :agent) }
  let(:member) { account.account_users.find_by!(user: user) }
  let(:context) { JrcRelationship::Context.new(member) }
  let(:assignment) { JrcRelationship::Assignment.create!(account: account, contact: create(:contact, account: account), owner: user) }
  let(:attributes) do
    { account: account, assignment: assignment, viewer: user, score: 50, band: 'risk', factors: [], calculated_at: Time.current,
      config_scope_key: 'account', config_version: 1, access_signature: context.access_signature, fingerprint: SecureRandom.hex(16) }
  end

  before { account.enable_features!('jrc_customer_master', 'jrc_relationship', 'jrc_crm') }

  it 'rejects formerly enabled CRM evidence after revocation even with empty source arrays' do
    snapshot = JrcRelationship::HealthSnapshot.create!(**attributes, signals: { '_source_ids' => {}, 'capabilities' => { 'crm' => true } })
    rows = JrcRelationship::HealthSnapshot.where(account: account, assignment: assignment, viewer: user)
    expect(described_class.scope(context, rows)).to exist(id: snapshot.id)
    account.disable_features!('jrc_crm')
    expect(described_class.scope(JrcRelationship::Context.new(member), rows)).to be_empty
  end

  it 'does not authorize an empty Service Desk measurement without current native module access' do
    JrcRelationship::HealthSnapshot.create!(**attributes, signals: { '_source_ids' => {}, 'capabilities' => { 'service_desk' => true } })
    rows = JrcRelationship::HealthSnapshot.where(account: account, assignment: assignment, viewer: user)
    expect(described_class.scope(context, rows)).to be_empty
  end

  it 'preserves authorized legacy history without rewriting its immutable evidence or requiring invented source facts' do
    snapshot = JrcRelationship::HealthSnapshot.create!(**attributes, signals: { '_source_ids' => {} })
    captured = snapshot.attributes.deep_dup
    rows = JrcRelationship::HealthSnapshot.where(account: account, assignment: assignment, viewer: user)
    expect(described_class.scope(context, rows)).to exist(id: snapshot.id)
    expect(snapshot.reload.attributes).to eq(captured)
  end

  it 'does not let the optional legacy-manifest branch bypass a known revoked capability' do
    JrcRelationship::HealthSnapshot.create!(**attributes, signals: { 'capabilities' => { 'crm' => true } })
    rows = JrcRelationship::HealthSnapshot.where(account: account, assignment: assignment, viewer: user)
    expect(described_class.scope(context, rows, require_manifest: false)).not_to be_empty
    account.disable_features!('jrc_crm')
    expect(described_class.scope(JrcRelationship::Context.new(member), rows, require_manifest: false)).to be_empty
  end

  it 'reuses live source relations in one statement without authorizing a foreign snapshot origin' do
    allowed = JrcRelationship::HealthSnapshot.create!(**attributes, signals: { '_source_ids' => {} })
    foreign_account = create(:account)
    foreign = create(:conversation, account: foreign_account, inbox: create(:inbox, account: foreign_account),
                                    contact: create(:contact, account: foreign_account))
    excluded = JrcRelationship::HealthSnapshot.create!(
      **attributes, fingerprint: SecureRandom.hex(16), signals: { '_source_ids' => { 'conversations' => [foreign.id] } }
    )
    rows = JrcRelationship::HealthSnapshot.where(account: account, assignment: assignment, viewer: user)
    ordinary = described_class.scope(context, rows).order(:id).pluck(:id)
    query = JrcCustomers::TimelineQuery.new
    scoped = described_class.scope(context, rows, query: query)
    repeated = described_class.scope(context, rows.where(id: [allowed.id, excluded.id]), query: query)
    first = query.apply(scoped).order(:id)
    second = query.apply(repeated).order(:id)

    expect(ordinary).to eq([allowed.id])
    expect(first.pluck(:id)).to eq(ordinary)
    expect(second.pluck(:id)).to eq(ordinary)
    definitions = first.to_sql.scan(/"(customer_timeline_source_\d+)" AS MATERIALIZED/)
    expect(definitions).not_to be_empty
    expect(definitions.uniq).to eq(definitions)
  end

  it 'rechecks a fresh factored snapshot after current CRM capability is revoked without rewriting its evidence' do
    snapshot = JrcRelationship::HealthSnapshot.create!(**attributes, signals: { '_source_ids' => {}, 'capabilities' => { 'crm' => true } })
    original = snapshot.attributes.deep_dup
    rows = JrcRelationship::HealthSnapshot.where(account: account, assignment: assignment, viewer: user)
    query = JrcCustomers::TimelineQuery.new
    expect(query.apply(described_class.scope(context, rows, query: query))).to exist(id: snapshot.id)

    account.disable_features!('jrc_crm')
    fresh = JrcRelationship::Context.new(member.reload)
    current_query = JrcCustomers::TimelineQuery.new
    expect(current_query.apply(described_class.scope(fresh, rows, query: current_query))).to be_empty
    expect(snapshot.reload.attributes).to eq(original)
  end
end
