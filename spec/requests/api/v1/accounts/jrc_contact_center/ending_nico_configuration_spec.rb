# frozen_string_literal: true

require 'rails_helper'

# Authenticated native configuration and persistence. External clients expose
# configuration only; no provider operation or production grant is performed.
RSpec.describe 'Native Nico ending configuration', type: :request do
  include_context 'with native ending rule configuration'

  let(:headers) { actor.create_new_auth_token }
  let(:rights) do
    %w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_operate
       jrc_contact_center_recordings_view jrc_contact_center_recordings_listen]
  end
  let(:role) { create(:custom_role, account: account, permissions: rights) }
  let(:configured) { false }
  let(:openai) { instance_double(JrcVoiceQuality::OpenaiClient, configured?: configured) }
  let(:supabase) { instance_double(JrcVoiceQuality::SupabaseClient, configured?: configured) }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/acw_policy/ending_rules" }
  let(:input) do
    { 'code' => 'SYNTHETIC_NICO', 'name' => 'SYNTHETIC native Nico rule', 'reason_code' => 'SYNTHETIC_REASON',
      'queue_id' => queue.id.to_s, 'scope_revision' => scope.integrity_sha256, 'timing' => 'call_end',
      'destination_schema_version' => 3, 'active' => false, 'execution_mode' => 'agent_confirmation',
      'conditions' => { 'outcome_codes' => [] }, 'actions' => [{ 'kind' => 'nico', 'parameters' => {} }] }
  end

  before do
    account.enable_features!('custom_roles')
    member.update!(role: :agent, custom_role: role)
    allow(JrcVoiceQuality::OpenaiClient).to receive(:new).with(account: account).and_return(openai)
    allow(JrcVoiceQuality::SupabaseClient).to receive(:new).and_return(supabase)
  end

  it 'saves and reloads an explicitly inactive Nico draft without requiring external availability or creating work' do
    post path, headers: headers, as: :json, params: { private_rule: input, expected_revision: policy.revision }
    expect(response).to have_http_status(:ok)
    saved = response.parsed_body.fetch('item')
    expect(saved).to include('destination_schema_version' => 3, 'active' => false, 'actions' => input.fetch('actions'))
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to eq([saved])
    options = response.parsed_body.fetch('editor_context').fetch('destination_options').fetch('nico')
    expect(options).to eq('reference_available' => true, 'configuration_available' => false)
  end

  it 'never arms or enqueues a saved inactive Nico draft' do
    post path, headers: headers, as: :json, params: { private_rule: input, expected_revision: policy.revision }
    expect(response).to have_http_status(:ok)
    expect(JrcContactCenter::EndingActionReadiness.where(account: account)).to be_empty
    expect(JrcContactCenter::EndingDestinationAttempt.where(account: account)).to be_empty
    expect(JrcContactCenter::EndingNicoInvocation.where(account: account)).to be_empty
  end

  it 'refuses an active rule without native provider configuration, retaining the exact previous catalogue' do
    previous = ending_rule_write_counts
    post path, headers: headers, as: :json, params: { private_rule: input.merge('active' => true), expected_revision: policy.revision }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body.fetch('error')).to eq('ending_nico_configuration_unavailable')
    expect(ending_rule_write_counts).to eq(previous)
  end

  context 'when the account provider and persistence are configured' do
    let(:configured) { true }

    it 'saves the new active definition without implicitly arming or executing it' do
      post path, headers: headers, as: :json, params: { private_rule: input.merge('active' => true), expected_revision: policy.revision }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('item')).to include('active' => true, 'destination_schema_version' => 3)
      expect(JrcContactCenter::EndingActionReadiness.where(account: account)).to be_empty
      expect(JrcContactCenter::EndingDestinationAttempt.where(account: account)).to be_empty
    end

    it 'does not reinterpret a schema-two or implicit historical Nico entry as newly executable' do
      [input.merge('destination_schema_version' => 2), input.except('destination_schema_version')].each do |legacy|
        post path, headers: headers, as: :json, params: { private_rule: legacy, expected_revision: policy.revision }
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.fetch('error')).to eq('ending_action_destination_unavailable')
      end
      expect(JrcContactCenter::EndingActionVersion.where(account: account)).to be_empty
    end

    it 'rejects provider, recording, actor and prompt overrides rather than accepting caller execution context' do
      %w[provider model prompt recording_id account_id user_id].each do |field|
        invalid = input.deep_dup
        invalid.fetch('actions').first['parameters'] = { field => 'SYNTHETIC forbidden override' }
        post path, headers: headers, as: :json, params: { private_rule: invalid, expected_revision: policy.revision }
        expect(response).to have_http_status(:unprocessable_entity)
      end
      expect(JrcContactCenter::EndingActionVersion.where(account: account)).to be_empty
    end

    it 'requires the current explicit listening right even when configuration permission remains' do
      role.update!(permissions: rights - ['jrc_contact_center_recordings_listen'])
      post path, headers: headers, as: :json, params: { private_rule: input, expected_revision: policy.revision }
      expect(response).to have_http_status(:unauthorized)
      get path, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to be_empty
      expect(response.parsed_body.fetch('editor_context').fetch('destination_options').fetch('nico'))
        .to eq('reference_available' => false, 'configuration_available' => false)
      expect(JrcContactCenter::EndingActionVersion.where(account: account)).to be_empty
    end
  end
end
