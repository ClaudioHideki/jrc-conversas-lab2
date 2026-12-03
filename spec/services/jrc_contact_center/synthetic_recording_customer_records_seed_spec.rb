require 'rails_helper'
require Rails.root.join('script/jrc_call_center_recordings_seed')

RSpec.describe JrcContactCenter::SyntheticRecordingCustomerRecordsSeed, :pabx do
  include_context 'with native manual recording ticket intake'

  def mark_owned_source
    ids = [record.id] + (1..25).reject { |id| id == record.id }.first(23)
    marker = { 'source_sha' => ENV.fetch('GITHUB_SHA'), 'record_ids' => ids }
    account.update!(settings: account.settings.merge(JrcContactCenter::SyntheticRecordingsSeed::MARKER => marker))
  end

  it 'rejects an ordinary account before enabling CRM, creating records or changing any member right' do
    mark_owned_source
    rights = role.reload.permissions
    flags = account.reload.feature_flags
    expect { described_class.call(account: account, operator: member, viewer: member, record: record) }
      .to raise_error(RuntimeError, 'Exact owned recording customer context identities required')
    expect(role.reload.permissions).to eq(rights)
    expect(account.reload.feature_flags).to eq(flags)
    expect(JrcCrm::Deal.where(account: account)).to be_empty
  end

  it 'rejects a foreign fixture viewer before any explicit test rights or CRM records are created' do
    mark_owned_source
    account.update!(name: 'SYNTHETIC pause denied-context-recordings')
    foreign = create(:user, account: create(:account)).account_users.sole
    rights = role.reload.permissions
    flags = account.reload.feature_flags
    expect { described_class.call(account: account, operator: member, viewer: foreign, record: record) }
      .to raise_error(RuntimeError, 'Exact owned recording customer context identities required')
    expect(role.reload.permissions).to eq(rights)
    expect(account.reload.feature_flags).to eq(flags)
    expect(JrcCrm::Deal.where(account: account)).to be_empty
  end

  it 'keeps the actual commercial fixture within its source unit and native ownership scope' do
    mark_owned_source
    account.update!(name: 'SYNTHETIC pause scoped-context-recordings')
    viewer = create(:user, account: account).account_users.sole
    coverage = account.jrc_crm_user_business_units.where(user: actor).sole
    coverage.update!(scope: 'BUSINESS_UNIT', company: company, business_unit: business)
    member.update!(crm_enabled: true)
    # Only unrelated fixture branches are substituted; actual CRM rows, rights and SQL visibility remain native.
    allow(described_class).to receive_messages(projects!: {}, relationship!: {})
    result = described_class.call(account: account, operator: member, viewer: viewer, record: record)
    records = account.jrc_crm_deals.where(id: result.fetch(:deal_ids) + [result.fetch(:private_deal_id)])
    expect(records.count).to eq(27)
    expect(records.distinct.pluck(:business_unit_id)).to eq([business.id])
    sources = JrcCustomers::SubjectSources.new(account: account, user: actor, account_user: member, contact: sd_contact)
    expect(sources.deals.pluck(:id).map(&:to_s)).to match_array(result.fetch(:deal_ids))
    expect(sources.deals.exists?(id: result.fetch(:private_deal_id))).to be(false)
    unscoped = records.find(result.fetch(:deal_ids).first).dup
    unscoped.business_unit_id = nil
    unscoped.save!
    expect(sources.deals.exists?(id: unscoped.id)).to be(false)
    other = account.jrc_crm_business_units.create!(operating_company: company, code: 'B', name: 'SYNTHETIC excluded business')
    outside = unscoped.dup
    outside.business_unit_id = other.id
    outside.save!
    expect(sources.deals.exists?(id: outside.id)).to be(false)
    expect(sources.deals.count).to eq(26)
  end
end
