# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Recording timeline native Relationship audit', :pabx do
  include_context 'with native recording Relationship intake'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/action_timeline" }
  let(:headers) { actor.create_new_auth_token }

  it 'reads the existing action/activity events and live native deadlines, retaining missing native correlation as missing' do
    result = JrcContactCenter::RecordingRelationshipWrite.new(account: account, member: member).call(record.id, relationship_input)
    activity = account.jrc_crm_activities.find(result.fetch(:activity_id))
    before = JrcCrm::AuditEvent.where(account: account).count
    expect(provider).not_to receive(:find_analysis)
    get path, headers: headers, params: { source: 'relationship' }, as: :json
    items = response.parsed_body.fetch('items')
    expect([response.status, items.empty?]).to eq([200, false])
    expect(items).to all(include('event_type' => 'relationship_event', 'correlation_id' => nil))
    activity_events = items.select { |item| item.dig('target', 'kind') == 'crm_activity' }
    ids = activity_events.map { |item| item.dig('target', 'id') }.uniq
    deadlines = activity_events.map { |item| item.dig('current', 'due_at') }.uniq
    expect([activity_events.empty?, ids, deadlines]).to eq([false, [activity.id.to_s], [activity.due_at.iso8601(6)]])
    expect(response.body).not_to include('control_desk_recording_origin', 'control_desk_request_sha256', 'from_value', 'to_value')
    expect(JrcCrm::AuditEvent.where(account: account).count).to eq(before)
    role.update!(permissions: role.permissions - ['jrc_relationship_view'])
    get path, headers: headers, params: { source: 'relationship' }, as: :json
    expect([response.status, response.parsed_body.key?('items')]).to eq([401, false])
  end
end
