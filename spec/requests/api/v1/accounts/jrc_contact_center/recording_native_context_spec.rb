# frozen_string_literal: true

require 'rails_helper'

# Exercise the unchanged call/customer APIs reused by recording details. Never grant native directory access from a recording right.
RSpec.describe 'Native authorized call context reused by recordings', :pabx do
  include_context 'with native authorized quality review source'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/call_sessions/#{source_call.id}" }
  let(:headers) { actor.create_new_auth_token }
  let(:contact) { create(:contact, account: account, company_id: company.id, name: 'SYNTHETIC authorized recording customer') }
  let(:directory_rights) { recording_rights + %w[jrc_contact_center_operate contact_manage] }

  before do
    account.enable_features!('jrc_customer_master')
    role.update!(permissions: directory_rights)
    source_call.update!(contact_id: contact.id, company_id: company.id)
  end

  it 'returns only the explicitly linked covered customer and separately authorized native master entry' do
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('account_id')).to eq(account.id.to_s)
    item = response.parsed_body.fetch('item')
    expect(item).to include('id' => source_call.id, 'external_session_id' => record.external_unique_id, 'contact_id' => contact.id)
    expect(item.fetch('customer')).to include('status' => 'identified', 'identity_source' => 'call_contact_link',
                                              'directory' => { 'contact_id' => contact.id.to_s })
    expect(item.fetch('customer').fetch('contacts')).to contain_exactly(include('id' => contact.id.to_s, 'name' => contact.name))
  end

  it 'preserves authorized call context while denying master access without its independent native right' do
    role.update!(permissions: directory_rights - ['contact_manage'])
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    customer = response.parsed_body.fetch('item').fetch('customer')
    expect(customer).to include('status' => 'identified', 'directory' => nil)
    expect(customer.fetch('contacts')).to contain_exactly(include('id' => contact.id.to_s))
    expect(role.reload.permissions).not_to include('contact_manage')
  end

  it 'does not convert listening or human-review rights into customer operational access' do
    role.update!(permissions: recording_rights + ['jrc_contact_center_quality_review'])
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item').fetch('customer')).to eq('status' => 'restricted', 'contacts' => [], 'ambiguous' => false)
    expect(response.body).not_to include(contact.name)
  end

  it 'revalidates the current corporate coverage on the reused call read before returning customer context' do
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(contact.name)
    expect(source_call.reload.contact_id).to eq(contact.id)
  end

  it 'revalidates native master access after a role changes without modifying the explicit customer link' do
    get path, headers: headers, as: :json
    expect(response.parsed_body.fetch('item').fetch('customer').fetch('directory')).to eq('contact_id' => contact.id.to_s)
    role.update!(permissions: directory_rights - ['contact_manage'])
    get path, headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item').fetch('customer').fetch('directory')).to be_nil
    expect(source_call.reload.contact_id).to eq(contact.id)
  end

  it 'denies a nonmember Account before exposing the linked call or customer' do
    foreign = create(:account)
    get path.sub("accounts/#{account.id}", "accounts/#{foreign.id}"), headers: headers, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include(contact.name, record.external_unique_id)
  end

  context 'with native CRM and Relationship history under a business-unit grant' do
    let(:assignment) do
      JrcRelationship::Assignment.create!(account: account, company: company, owner: actor, business_unit: business, status: 'active')
    end

    before do
      account.enable_features!('jrc_crm', 'jrc_relationship')
      role.update!(permissions: directory_rights + %w[jrc_crm jrc_relationship_view jrc_relationship_manage])
      member.update!(crm_enabled: true)
    end

    it 'reads authorized audit origins within the unchanged native statement timeout without exporting private metadata' do
      direct = JrcCustomers::Audit.record!(account: account, actor: actor, resource: contact, event_type: 'customer_contact_updated')
      related = JrcCustomers::Audit.record!(account: account, actor: actor, resource: assignment, event_type: 'relationship_updated',
                                            metadata: { assignment_id: assignment.id.to_s, private_snapshot: 'PRIVATE_TIMELINE_CANARY' })
      timeout = ApplicationRecord.connection.select_value('SHOW statement_timeout')

      get "/api/v1/accounts/#{account.id}/customers/contacts/#{contact.id}/timeline", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      audits = response.parsed_body.fetch('payload').select { |row| row.fetch('source') == 'audit' }
      expect(audits.pluck('id')).to include(direct.id, related.id)
      expect(response.body).not_to include('PRIVATE_TIMELINE_CANARY', 'private_snapshot')
      expect(ApplicationRecord.connection.select_value('SHOW statement_timeout')).to eq(timeout)
      expect(account.jrc_crm_user_business_units.where(user: actor).pluck(:scope)).to eq(['BUSINESS_UNIT'])
    end

    it 'withdraws Relationship audit origins after current rights are removed while retaining native contact history' do
      direct = JrcCustomers::Audit.record!(account: account, actor: actor, resource: contact, event_type: 'customer_contact_updated')
      related = JrcCustomers::Audit.record!(account: account, actor: actor, resource: assignment, event_type: 'relationship_updated',
                                            metadata: { assignment_id: assignment.id.to_s })
      role.update!(permissions: role.permissions - %w[jrc_relationship_view jrc_relationship_manage])

      get "/api/v1/accounts/#{account.id}/customers/contacts/#{contact.id}/timeline", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      audits = response.parsed_body.fetch('payload').select { |row| row.fetch('source') == 'audit' }
      expect(audits.pluck('id')).to include(direct.id)
      expect(audits.pluck('id')).not_to include(related.id)
      expect(role.reload.permissions).not_to include('jrc_relationship_view', 'jrc_relationship_manage')
    end

    it 'keeps company playbook history out of a contact and withdraws it after current CRM access is revoked' do
      book = JrcRelationship::Playbook.create!(account: account, name: 'SYNTHETIC unit history', trigger_kind: 'health', active: true,
                                               steps: [{ 'kind' => 'activity', 'title' => 'SYNTHETIC follow-up', 'after_days' => 1,
                                                         'step_key' => 'follow-up' }])
      JrcRelationship::Playbooks.new(JrcRelationship::Context.new(member)).run!(assignment, 'health', playbook_id: book.id)

      get "/api/v1/accounts/#{account.id}/customers/contacts/#{contact.id}/timeline", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('payload').pluck('source')).not_to include('relationship_playbook_execution')
      company_timeline = "/api/v1/accounts/#{account.id}/customers/companies/#{company.id}/timeline"

      get company_timeline, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('payload').pluck('source')).to include('relationship_playbook_execution')
      account.disable_features!('jrc_crm')

      get company_timeline, headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('payload').pluck('source')).not_to include('relationship_playbook_execution')
    end
  end
end
