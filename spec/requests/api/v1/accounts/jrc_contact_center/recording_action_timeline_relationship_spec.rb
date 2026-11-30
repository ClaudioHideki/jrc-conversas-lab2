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
    expect(response).to have_http_status(:ok)
    items = response.parsed_body.fetch('items')
    expect(items).not_to be_empty
    expect(items).to all(include('event_type' => 'relationship_event', 'correlation_id' => nil))
    activity_events = items.select { |item| item.dig('target', 'kind') == 'crm_activity' }
    expect(activity_events).not_to be_empty
    expect(activity_events.map { |item| item.dig('target', 'id') }.uniq).to eq([activity.id.to_s])
    expect(activity_events.map { |item| item.dig('current', 'due_at') }.uniq).to eq([activity.due_at.iso8601(6)])
    expect(response.body).not_to include('control_desk_recording_origin', 'control_desk_request_sha256', 'from_value', 'to_value')
    expect(JrcCrm::AuditEvent.where(account: account).count).to eq(before)
    role.update!(permissions: role.permissions - ['jrc_relationship_view'])
    get path, headers: headers, params: { source: 'relationship' }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
  end
end
