require 'rails_helper'

RSpec.describe JrcCustomers::TimelineQuery, :pabx do
  include_context 'with native authorized quality review source'

  let(:query) { described_class.new }
  let(:table) { JrcCrm::BusinessUnit.arel_table }
  let(:native_units) do
    account.jrc_crm_business_units.where(id: JrcCrm::CorporateCoverage.new(account: account, user: actor).unit_ids)
  end
  let(:hidden) { account.jrc_crm_business_units.create!(operating_company: company, code: 'B', name: 'SYNTHETIC hidden unit') }

  it 'reuses an identical authorized relation without duplicating its definition or granting another unit' do
    hidden
    first = query.ids(native_units)
    repeated = query.ids(native_units)
    rows = query.apply(account.jrc_crm_business_units.where(table[:id].in(first).or(table[:id].in(repeated))))

    expect(rows.to_sql.scan(' AS MATERIALIZED ').length).to eq(1)
    expect(rows.pluck(:id)).to eq([business.id])
  end

  it 'does not merge two different scopes merely because they share a model' do
    query.ids(native_units)
    denied = query.ids(native_units.where(id: hidden.id))
    rows = query.apply(account.jrc_crm_business_units.where(table[:id].in(denied)))

    expect(rows.to_sql.scan(' AS MATERIALIZED ').length).to eq(2)
    expect(rows).not_to exist
  end

  it 'rechecks live corporate coverage even when the same query object is reused' do
    rows = query.apply(account.jrc_crm_business_units.where(table[:id].in(query.ids(native_units))))
    expect(rows.pluck(:id)).to eq([business.id])

    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }

    expect(rows.pluck(:id)).to be_empty
    expect(account.jrc_crm_user_business_units.where(user: actor, active: true)).not_to exist
  end

  it 'keeps dependent authorized subqueries valid through repeated application and pagination' do
    authorized = account.jrc_crm_business_units.where(table[:id].in(query.ids(native_units)))
    parent = account.jrc_crm_business_units.where(table[:id].in(query.ids(authorized)))
    first = query.apply(parent).order(:id).limit(1)
    repeated = query.apply(parent).order(:id).limit(1)

    expect([first.pluck(:id), repeated.pluck(:id)]).to eq([[business.id], [business.id]])
    expect(first.to_sql).to eq(repeated.to_sql)
  end
end
