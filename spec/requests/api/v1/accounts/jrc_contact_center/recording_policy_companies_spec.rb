# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Recording policies use current Cadastro Mestre client authority', type: :request do
  let(:account) { create(:account) }
  let(:actor) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: actor) }
  let(:headers) { actor.create_new_auth_token }
  let(:issuer) { account.master_companies.create!(name: 'SYNTHETIC issuer', relationship_type: 'internal') }
  let(:business) { account.jrc_crm_business_units.create!(operating_company: issuer, code: 'CLIENT', name: 'SYNTHETIC unit') }
  let(:unit) do
    JrcContactCenter::Unit.create!(account: account, code: 'CLIENT', name: 'SYNTHETIC client policy unit', kind: 'sac',
                                   settings: { issuer_company_id: issuer.id, business_unit_id: business.id })
  end
  let(:client) { account.master_companies.create!(name: 'SYNTHETIC client A', relationship_type: 'customer') }
  let(:other_client) { account.master_companies.create!(name: 'SYNTHETIC client B', relationship_type: 'customer') }
  let(:key) { JrcContactCenter::RecordingPolicyDraft::KEY }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/unit_recording_policy_drafts/#{unit.id}" }
  let(:row) do
    { 'id' => '11111111-1111-4111-8111-111111111111', 'name' => 'SYNTHETIC client recording policy', 'priority' => 0,
      'active' => true, 'mode' => 'on_demand', 'notice' => 'SYNTHETIC protected notice', 'retention_days' => nil,
      'criteria' => JrcContactCenter::RecordingPolicyCriteria::COMPANY_CATEGORIES.index_with { [] }.merge('company_ids' => [client.id.to_s]),
      'whole_unit_confirmed' => false }
  end
  let(:definition) { { 'schema_version' => 4, 'policies' => [row] } }

  before do
    account.enable_features!('jrc_contact_center', 'jrc_customer_master', 'custom_roles', 'audit_logs')
    member.update!(custom_role: create(:custom_role, account: account, permissions: %w[
                                         jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_audit contact_manage
                                       ]))
    account.jrc_crm_user_business_units.create!(user: actor, scope: 'BUSINESS_UNIT', company: issuer,
                                                business_unit: business, active: true, structure_managed: true)
  end

  def input(value = definition)
    { recording_policy_draft: value, expected_revision: JrcContactCenter::ConfigurationRevision.token(unit.reload) }
  end

  def review(value = definition, **extra)
    payload = input(value).merge(extra)
    post "#{path}/review", headers: headers, params: payload, as: :json
    payload.merge(expected_context: response.parsed_body['expected_context'])
  end

  def save_reviewed
    payload = review
    expect(response).to have_http_status(:ok)
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:ok)
    response.parsed_body.fetch('draft')
  end

  it 'projects only native account client companies and excludes issuers without creating another directory' do
    client
    other_client
    foreign = create(:account).master_companies.create!(name: 'SYNTHETIC foreign secret', relationship_type: 'customer')
    before = account.master_companies.count
    get "#{path}/criteria", headers: headers, params: { category: 'company_ids' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.slice('account_id', 'unit_id', 'category')).to eq(
      'account_id' => account.id.to_s, 'unit_id' => unit.id.to_s, 'category' => 'company_ids'
    )
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([client.id.to_s, other_client.id.to_s])
    expect(response.body).not_to include(issuer.name, foreign.name)
    expect(account.master_companies.count).to eq(before)
    expect(response.headers['Cache-Control']).to eq('private, no-store')
  end

  it 'uses native search and bounded pagination while retaining account isolation' do
    21.times { |index| account.master_companies.create!(name: format('SYNTHETIC page %02d', index), relationship_type: 'customer') }
    get "#{path}/criteria", headers: headers, params: { category: 'company_ids', q: 'SYNTHETIC page', page: '2' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('meta')).to eq('total' => 21, 'page' => 2, 'per_page' => 20, 'pages' => 2)
    expect(response.parsed_body.fetch('items').sole.fetch('name')).to eq('SYNTHETIC page 20')
    get "#{path}/criteria", headers: headers, params: { category: 'company_ids', q: '%', page: '1' }
    expect(response.parsed_body.fetch('items')).to eq([])
  end

  it 'requires both configuration authority and the existing directory permission with no automatic grants' do
    member.custom_role.update!(permissions: member.custom_role.permissions - ['contact_manage'])
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('criteria_capabilities')).to eq('company_ids' => false)
    get "#{path}/criteria", headers: headers, params: { category: 'company_ids' }
    expect(response).to have_http_status(:unauthorized)
    review
    expect(response).to have_http_status(:unauthorized)
    expect(unit.reload.settings).not_to have_key(key)
    member.custom_role.update!(permissions: ['contact_manage'])
    get "#{path}/criteria", headers: headers, params: { category: 'company_ids' }
    expect(response).to have_http_status(:unauthorized)
  end

  it 'does not expose the company catalog when the native Cadastro Mestre feature is disabled' do
    account.disable_features!('jrc_customer_master')
    get "#{path}/criteria", headers: headers, params: { category: 'company_ids' }
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include(client.name)
  end

  it 'rejects issuer, foreign client and unauthorized unit references without leaking names' do
    foreign = create(:account).master_companies.create!(name: 'SYNTHETIC secret client', relationship_type: 'customer')
    [issuer, foreign].each do |record|
      candidate = definition.deep_dup
      candidate.fetch('policies').first.fetch('criteria')['company_ids'] = [record.id.to_s]
      review(candidate)
      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(record.name)
      review(definition, preview_company_id: record.id.to_s)
      expect(response).to have_http_status(:not_found)
    end
    hidden = JrcContactCenter::Unit.create!(account: account, code: 'HIDDEN', name: 'SYNTHETIC unassigned', kind: 'sac')
    get "#{path.rpartition('/').first}/#{hidden.id}", headers: headers
    expect(response).to have_http_status(:not_found)
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'previews client-only intent and preserves OR within companies without inferring a client from the issuer' do
    candidate = definition.deep_dup
    candidate.fetch('policies').first.fetch('criteria')['company_ids'] << other_client.id.to_s
    [client, other_client].each do |record|
      review(candidate, preview_company_id: record.id.to_s)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('selection')).to include(
        'selected_policy_id' => row.fetch('id'), 'applied' => false, 'provider_state' => 'not_verified'
      )
    end
    review(candidate)
    expect(response.parsed_body.fetch('selection')).to be_nil
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'allows disjoint client policies at equal priority and blocks overlapping client criteria' do
    second = row.deep_dup.merge('id' => '22222222-2222-4222-8222-222222222222')
    second.fetch('criteria')['company_ids'] = [other_client.id.to_s]
    candidate = definition.merge('policies' => [row, second])
    review(candidate, preview_company_id: other_client.id.to_s)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('selection').fetch('selected_policy_id')).to eq(second.fetch('id'))
    second.fetch('criteria')['company_ids'] << client.id.to_s
    review(candidate)
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('recording_policy_priority_conflict')
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'persists schema four in the existing setting and keeps notices redacted from the native audit' do
    saved = save_reviewed
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.slice('draft', 'criteria_state')).to eq('draft' => saved, 'criteria_state' => 'current')
    expect(unit.reload.settings.fetch(key).fetch('policies').sole.fetch('criteria').fetch('company_ids')).to eq([client.id.to_s])
    audit = Audited.audit_class.where(auditable: unit, action: 'update').last
    expect(audit.audited_changes.to_json).not_to include(row.fetch('notice'))
    expect(audit.audited_changes.to_json).to include(Digest::SHA256.hexdigest(row.fetch('notice')))
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'rejects changed client context after review rather than saving stale consent' do
    payload = review
    expect(response).to have_http_status(:ok)
    client.update!(name: 'SYNTHETIC revised company')
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:conflict)
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'reauthorizes current directory access for reads, review and overwrite of an already stored policy' do
    saved = save_reviewed
    payload = review
    member.custom_role.update!(permissions: member.custom_role.permissions - ['contact_manage'])
    count = Audited.audit_class.where(auditable: unit).count
    get path, headers: headers
    expect(response).to have_http_status(:unauthorized)
    review({ 'schema_version' => 4, 'policies' => [] })
    expect(response).to have_http_status(:unauthorized)
    patch path, headers: headers, params: payload, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(unit.reload.settings.fetch(key)).to eq(saved)
    expect(Audited.audit_class.where(auditable: unit).count).to eq(count)
  end

  it 'blocks explicit schema-four downgrade on both review and save while preserving history' do
    saved = save_reviewed
    legacy = { mode: 'on_demand', queue_scope: 'unit', queue_ids: [], notice: '', retention_days: nil, whole_unit_confirmed: true }
    third = { 'schema_version' => 3, 'policies' => [] }
    [legacy, third].each do |value|
      review(value)
      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body.fetch('error')).to eq('recording_policy_downgrade_blocked')
      patch path, headers: headers, params: input(value), as: :json
      expect(response).to have_http_status(:conflict)
    end
    expect(unit.reload.settings.fetch(key)).to eq(saved)
  end

  it 'rejects malformed catalog selectors without a server error or side effects' do
    selector = { category: 'company_ids' }
    [{ page: '0' }, { page: '1e2' }, { q: ['SYNTHETIC'] }, { q: "SYNTHETIC\0" }, { category: 'call_types' }].each do |values|
      get "#{path}/criteria", headers: headers, params: selector.merge(values)
      expect(response).to have_http_status(:unprocessable_entity)
    end
    expect(unit.reload.settings).not_to have_key(key)
  end

  it 'redacts protected client policy detail after directory revocation while preserving its native digest' do
    save_reviewed
    audit = Audited.audit_class.where(auditable: unit, action: 'update').last
    audit_path = "/api/v1/accounts/#{account.id}/jrc_contact_center/configuration_audits"
    get "#{audit_path}/#{audit.id}", headers: headers
    expect(response).to have_http_status(:ok)
    visible = response.parsed_body.fetch('item')
    expect(visible.dig('after', 'settings', key, 'policies').sole.dig('criteria', 'company_ids')).to eq([client.id.to_s])
    member.custom_role.update!(permissions: (member.custom_role.permissions - ['contact_manage']) + ['jrc_contact_center_reports'])
    get "#{audit_path}/#{audit.id}", headers: headers
    expect(response).to have_http_status(:ok)
    hidden = response.parsed_body.fetch('item')
    expect(hidden.fetch('audit_sha256')).to eq(visible.fetch('audit_sha256'))
    expect(hidden.dig('after', 'settings')).not_to have_key(key)
    expect(hidden.fetch('omitted_fields')).to include("settings.#{key}")
    expect(response.body).not_to include(row.fetch('name'), row.fetch('notice'))
  end

  it 'redacts list and CSV without mutating stored policy or historical audit snapshots' do
    saved = save_reviewed
    audit = Audited.audit_class.where(auditable: unit, action: 'update').last
    original = audit.audited_changes.deep_dup
    audit_path = "/api/v1/accounts/#{account.id}/jrc_contact_center/configuration_audits"
    member.custom_role.update!(permissions: (member.custom_role.permissions - ['contact_manage']) + ['jrc_contact_center_reports'])
    get audit_path, headers: headers, params: { resource_type: 'unit', page: '1' }
    expect(response).to have_http_status(:ok)
    listed = response.parsed_body.fetch('items').find { |item| item.fetch('id') == audit.id }
    expect(listed).not_to be_nil
    expect(listed.dig('after', 'settings')).not_to have_key(key)
    get "#{audit_path}/export", headers: headers, params: { resource_type: 'unit' }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(row.fetch('name'), row.fetch('notice'), 'company_ids')
    expect([unit.reload.settings.fetch(key), audit.reload.audited_changes]).to eq([saved, original])
  end
end
