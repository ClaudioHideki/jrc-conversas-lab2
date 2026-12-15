require 'rails_helper'

RSpec.describe 'Authenticated local configuration review preparation', :approval_core, type: :request do
  let(:scope) { approval_scope }
  let(:account) { scope.fetch(:account) }
  let(:actor) do
    approval_actor(scope, permissions: JrcApprovals::Authorization::PERMISSIONS +
      %w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_audit])
  end
  let(:headers) { actor.user.create_new_auth_token }
  let(:unit) do
    JrcContactCenter::Unit.create!(
      account: account, code: 'REVIEW', name: 'SYNTHETIC local review', kind: 'sac',
      settings: { issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id }
    )
  end
  let(:audits) do
    Audited.audit_class.where(associated: account, auditable: unit, comment: JrcContactCenter::ConfigurationAudit::COMMENT)
  end
  let(:original) { audits.order(:id).last! }
  let(:url) do
    "/api/v1/accounts/#{account.id}/jrc_contact_center/configuration_audits/#{original.id}/configuration_review"
  end
  let(:key) { SecureRandom.uuid }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    JrcContactCenter::AccessGrant.create!(account: account, account_user: actor, eligible: true)
    unit
  end

  def preview
    get url, headers: headers
    expect(response).to have_http_status(:ok)
    response.parsed_body.fetch('item')
  end

  def payload(context)
    { configuration_review: { expected_context: context.fetch('expected_context'), impact_confirmed: true,
                              justification: 'SYNTHETIC reviewed local impact', request_key: key } }
  end

  it 'previews current configured references without writing a review or claiming provider application' do
    before = audits.count
    current = preview
    expect(current.fetch('expected_context')).to match(/\A[0-9a-f]{64}\z/)
    expect(current.fetch('impact')).to include('provider_state' => 'not_verified', 'provider_applied' => false)
    expect(current.fetch('audit_event_id')).to eq(original.id)
    expect(audits.count).to eq(before)
    expect(JrcApprovals::Request.where(account: account)).to be_empty
  end

  it 'records the exact reason and reviewed context in the existing immutable local audit only' do
    current = preview
    before = unit.reload.attributes
    post url, headers: headers, params: payload(current), as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('item').fetch('review_audit_id')
    record = audits.find(id)
    expect(record.user_id).to eq(actor.user_id)
    expect(record.audited_changes.fetch('configuration_review')).to include(
      'prepared_locally' => true, 'provider_applied' => false,
      'actor_member_id' => actor.id, 'base_audit_id' => original.id,
      'justification' => 'SYNTHETIC reviewed local impact', 'request_key' => key
    )
    expect(unit.reload.attributes).to eq(before)
    expect(record.audited_changes.except('configuration_review')).to eq(original.audited_changes)
    expect(JrcApprovals::Request.where(account: account)).to be_empty
  end

  it 'acknowledges only the same reviewed input and creates no duplicate local audit on replay' do
    body = payload(preview)
    post url, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('item').fetch('review_audit_id')
    before = audits.count
    post url, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('review_audit_id' => id, 'replayed' => true, 'current' => true)
    expect(audits.count).to eq(before)
    body.fetch(:configuration_review)[:justification] = 'SYNTHETIC different review'
    post url, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:conflict)
    expect(audits.count).to eq(before)
  end

  it 'requires a new explicit context after the source configuration changes' do
    body = payload(preview)
    unit.update!(name: 'SYNTHETIC concurrent configuration')
    before = audits.count
    post url, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:conflict)
    expect(audits.count).to eq(before)
    expect(response.parsed_body).to include('error' => 'configuration_review_stale')
  end

  it 'rejects new Central requests without review while keeping preview read only' do
    endpoint = "/api/v1/accounts/#{account.id}/approvals/requests"
    params = { approval_request: { key: 'contact_center.unit_configuration', resource_id: unit.id, idempotency_key: SecureRandom.uuid } }
    before = audits.count
    post endpoint, headers: headers, params: params, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include('CONFIGURATION_REVIEW_REQUIRED')
    expect(audits.count).to eq(before)
    expect(JrcApprovals::Request.where(account: account)).to be_empty
  end

  it 'withdraws access when the current profile loses either configure or audit authority' do
    body = payload(preview)
    %w[jrc_contact_center_configure jrc_contact_center_audit].each do |permission|
      saved = actor.custom_role.permissions
      actor.custom_role.update!(permissions: saved - [permission])
      before = audits.count
      post url, headers: headers, params: body, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(audits.count).to eq(before)
      actor.custom_role.update!(permissions: saved)
    end
  end

  it 'rejects missing confirmation, overrides and malformed input before creating any audit' do
    valid = payload(preview).fetch(:configuration_review)
    [
      valid.merge(impact_confirmed: false),
      valid.merge(actor_member_id: actor.id),
      valid.merge(request_key: 'invalid'),
      valid.merge(expected_context: false),
      valid.merge(justification: ''),
      valid.merge(justification: 'x' * 2001)
    ].each do |body|
      before = audits.count
      post url, headers: headers, params: { configuration_review: body }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(audits.count).to eq(before)
    end
  end

  it 'rejects another account route and audit without exposing its configuration' do
    other = create(:account)
    foreign = JrcContactCenter::Unit.create!(account: other, code: 'FOREIGN', name: 'SYNTHETIC denied review', kind: 'sac')
    audit = Audited.audit_class.find_by!(associated: other, auditable: foreign)
    get url.sub(original.id.to_s + '/configuration_review', audit.id.to_s + '/configuration_review'), headers: headers
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(foreign.name)
    get "/api/v1/accounts/#{other.id}/jrc_contact_center/configuration_audits/#{audit.id}/configuration_review", headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include(foreign.name)
  end
end
