# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Recording timeline native Service Desk history', :pabx do
  include_context 'with native manual recording ticket intake'

  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings/#{record.id}/action_timeline" }
  let(:headers) { actor.create_new_auth_token }

  before { role.update!(permissions: role.permissions + ['jrc_service_desk_history_view']) }

  it 'uses native ticket history permission, safe author and current state without exposing private creation data' do
    JrcContactCenter::RecordingTicketIntake.new(account: account, member: member).call(
      recording_id: record.id, unit_id: sd_unit.id, attributes: ticket_input.fetch('ticket'), idempotency_key: ticket_key
    )
    before = JrcServiceDesk::TicketEvent.where(account: account).count
    expect(provider).not_to receive(:find_analysis)
    get path, headers: headers, params: { source: 'tickets' }, as: :json
    expect(response).to have_http_status(:ok)
    items = response.parsed_body.fetch('items')
    expect(items).not_to be_empty
    expect(items.pluck('native_event')).to include('creation_context_recorded')
    expect(items).to all(include('event_type' => 'ticket_event'))
    expect(items.map { |item| item.dig('current', 'title') }.uniq).to eq([ticket_input.dig('ticket', 'title')])
    expect(response.body).not_to include(ticket_input.dig('ticket', 'description'), 'recording_origin', 'requester_id', 'service_fields')
    expect(JrcServiceDesk::TicketEvent.where(account: account).count).to eq(before)
    role.update!(permissions: role.permissions - ['jrc_service_desk_history_view'])
    get path, headers: headers, params: { source: 'tickets' }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
  end
end
