# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Recording timeline native Relationship audit', :pabx do
  include_context 'with native recording Relationship intake'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/action_timeline" }
  let(:headers) { actor.create_new_auth_token }

  it 'reads actual activity request correlation and live native deadlines, retaining other missing native correlation as missing' do
    result = JrcContactCenter::RecordingRelationshipWrite.new(account: account, member: member).call(record.id, relationship_input)
    activity = account.jrc_crm_activities.find(result.fetch(:activity_id))
    before = JrcCrm::AuditEvent.where(account: account).count
    expect(provider).not_to receive(:find_analysis)
    get path, headers: headers, params: { source: 'relationship' }
    items = response.parsed_body.fetch('items')
    expect([response.status, items.empty?, JrcCrm::AuditEvent.where(account: account).count]).to eq([200, false, before])
    expect(items).to all(include('event_type' => 'relationship_event'))
    created = items.select { |item| item['native_event'] == 'relationship_updated.control_desk_activity_created' }
    correlations = [created.map { |item| item['correlation_id'] }, (items - created).map { |item| item['correlation_id'] }]
    expect(correlations).to eq([[relationship_key], [nil] * (items.length - created.length)])
    activity_events = items.select { |item| item.dig('target', 'kind') == 'crm_activity' }
    ids = activity_events.map { |item| item.dig('target', 'id') }.uniq
    deadlines = activity_events.map { |item| item.dig('current', 'due_at') }.uniq
    expect([activity_events.empty?, ids, deadlines]).to eq([false, [activity.id.to_s], [activity.due_at.iso8601(6)]])
    expect(response.body).not_to include('control_desk_recording_origin', 'control_desk_request_sha256', 'from_value', 'to_value')
    role.update!(permissions: role.permissions - ['jrc_relationship_view'])
    get path, headers: headers, params: { source: 'relationship' }
    expect([response.status, response.parsed_body.key?('items')]).to eq([401, false])
  end

  it 'keeps legacy audit correlation absent even when the current activity has a native request identity' do
    result = JrcContactCenter::RecordingRelationshipWrite.new(account: account, member: member).call(record.id, relationship_input)
    activity = account.jrc_crm_activities.find(result.fetch(:activity_id))
    events = JrcCrm::AuditEvent.where(account: account, resource_type: activity.class.name, resource_id: activity.id)
    source = events.find_by!("metadata ->> 'action' = ?", 'control_desk_activity_created')
    legacy = JrcCustomers::Audit.record!(
      account: account, actor: actor, resource: activity, event_type: 'relationship_updated',
      metadata: { action: 'control_desk_activity_created' }, to_value: source.to_value.except('control_desk_request_id')
    )
    before = JrcCrm::AuditEvent.where(account: account).count
    get path, headers: headers, params: { source: 'relationship' }
    expect(response.status).to eq(200)
    legacy_item = response.parsed_body.fetch('items').find { |item| item['id'] == "relationship:#{legacy.id}" }
    expect(legacy_item).to include('correlation_id' => nil)
    expect(JrcCrm::AuditEvent.where(account: account).count).to eq(before)
    expect(source.reload.to_value.fetch('control_desk_request_id')).to eq(relationship_key)
  end

  it 'does not emit a request identity from another recording, call, account, schema or malformed audit value' do
    result = JrcContactCenter::RecordingRelationshipWrite.new(account: account, member: member).call(record.id, relationship_input)
    activity = account.jrc_crm_activities.find(result.fetch(:activity_id))
    events = JrcCrm::AuditEvent.where(account: account, resource_type: activity.class.name, resource_id: activity.id)
    source = events.find_by!("metadata ->> 'action' = ?", 'control_desk_activity_created')
    overrides = [{ 'recording_id' => record.id + 1 }, { 'call_session_id' => source_call.id + 1 }, { 'account_id' => account.id + 1 },
                 { 'schema_version' => 0 }, { 'control_desk_request_id' => 'PRIVATE-untrusted-non-UUID' }]
    hidden = overrides.map do |change|
      JrcCustomers::Audit.record!(
        account: account, actor: actor, resource: activity, event_type: 'relationship_updated',
        metadata: { action: 'control_desk_activity_created' }, to_value: source.to_value.merge(change)
      )
    end
    get path, headers: headers, params: { source: 'relationship' }
    expect(response.status).to eq(200)
    hidden_ids = hidden.map { |row| "relationship:#{row.id}" }
    items = response.parsed_body.fetch('items').select { |item| hidden_ids.include?(item['id']) }
    expect(items.length).to eq(overrides.length)
    expect(items).to all(include('correlation_id' => nil))
    expect(response.body).not_to include('PRIVATE-untrusted-non-UUID', 'control_desk_request_id', 'to_value')
  end
end
