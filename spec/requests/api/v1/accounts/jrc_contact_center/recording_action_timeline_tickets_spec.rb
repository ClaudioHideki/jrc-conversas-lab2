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
    items = response.parsed_body.fetch('items')
    expect([response.status, items.empty?]).to eq([200, false])
    expect(items).to all(include('event_type' => 'ticket_event'))
    expect([items.pluck('native_event'), items.map { |item| item.dig('current', 'title') }.uniq])
      .to match([include('creation_context_recorded'), [ticket_input.dig('ticket', 'title')]])
    expect(response.body).not_to include(ticket_input.dig('ticket', 'description'), 'recording_origin', 'requester_id', 'service_fields')
    expect(JrcServiceDesk::TicketEvent.where(account: account).count).to eq(before)
    role.update!(permissions: role.permissions - ['jrc_service_desk_history_view'])
    get path, headers: headers, params: { source: 'tickets' }, as: :json
    expect([response.status, response.parsed_body.key?('items')]).to eq([401, false])
  end
end
