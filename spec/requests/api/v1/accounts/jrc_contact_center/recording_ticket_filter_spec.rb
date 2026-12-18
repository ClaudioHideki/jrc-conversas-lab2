# frozen_string_literal: true

require 'rails_helper'
require 'csv'

RSpec.describe 'Native linked Service Desk protocol recording criterion', :pabx, type: :request do
  include_context 'with native manual recording ticket intake'

  let(:headers) { actor.create_new_auth_token }
  let(:path) { "/api/v1/accounts/#{account.id}/jrc_contact_center/recordings" }
  let(:ticket) do
    JrcContactCenter::RecordingTicketIntake.new(account: account, member: member).call(
      recording_id: record.id, unit_id: sd_unit.id, attributes: ticket_input.fetch('ticket'), idempotency_key: SecureRandom.uuid
    )
  end
  let(:unlinked_record) do
    call = source_call.dup
    call.assign_attributes(external_session_id: 'synthetic-protocol-unlinked', correlation_id: 'synthetic-protocol-unlinked-origin')
    call.save!
    JrcContactCenter::CallLeg.create!(account: account, call_session: call, account_user: member, queue: queue,
                                      direction: 'inbound', status: 'ended', started_at: call.started_at, ended_at: call.ended_at)
    duplicate = record.dup
    duplicate.external_unique_id = call.external_session_id
    duplicate.save!
    duplicate
  end

  before do
    allow(JrcVoiceQuality::AnalysisMetricReader).to receive(:new).and_return(
      instance_double(JrcVoiceQuality::AnalysisMetricReader, call: {})
    )
  end

  it 'uses the native Ticket number with or without its hash prefix and exposes only the authorized recording' do
    unlinked_record
    get path, headers: headers
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(2)
    [ticket.id.to_s, "##{ticket.id}"].each do |number|
      get path, headers: headers, params: { ticket_protocol: number }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
      expect(response.body).not_to include(ticket.description, 'recording_origin')
    end
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/context", headers: headers
    expect(response.parsed_body.fetch('capabilities').fetch('recording_ticket_filter')).to be(true)
  end

  it 'does not treat an ordinary same-contact Ticket as a linked recording' do
    ordinary = JrcServiceDesk::CreateTicketWorkflowService.new(user_context: sd_context).call(
      unit_id: sd_unit.id, attributes: ticket_input.fetch('ticket'), idempotency_key: SecureRandom.uuid
    )
    get path, headers: headers, params: { ticket_protocol: ordinary.id.to_s }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
    expect(response.parsed_body.fetch('items')).to eq([])
  end

  it 'returns an empty cohort for opaque foreign or nonexistent protocols without changing the criterion to all recordings' do
    ticket
    foreign = create(:jrc_sd_ticket, unit: sd_foreign_unit, title: 'SYNTHETIC foreign protocol')
    [foreign.id.to_s, '9223372036854775807'].each do |number|
      get path, headers: headers, params: { ticket_protocol: number }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('items')).to eq([])
      expect(response.parsed_body.fetch('meta').fetch('total')).to eq(0)
      expect(response.body).not_to include(foreign.title)
    end
  end

  it 'revalidates current Service Desk read permission and hides the filter without granting destination access' do
    number = ticket.id.to_s
    role.update!(permissions: role.permissions - ['jrc_service_desk_tickets_view'])
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/context", headers: headers
    expect(response.parsed_body.fetch('capabilities').fetch('recording_ticket_filter')).to be(false)
    get path, headers: headers, params: { ticket_protocol: number }
    expect(response).to have_http_status(:unauthorized)
    expect(response.parsed_body).not_to have_key('items')
    expect(response.body).not_to include(ticket.title)
  end

  it 'does not let recording authority replace a withdrawn native Service Desk unit membership' do
    number = ticket.id.to_s
    sd_membership.update!(active: false)
    get path, headers: headers, params: { ticket_protocol: number }
    expect(response).to have_http_status(:unauthorized)
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('meta').fetch('total')).to eq(1)
  end

  it 'retains the independent native linked-recording listening prerequisite rather than broadening consult permission' do
    number = ticket.id.to_s
    role.update!(permissions: role.permissions - ['jrc_contact_center_recordings_listen'])
    get path, headers: headers, params: { ticket_protocol: number }
    expect(response).to have_http_status(:unauthorized)
    get path, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
  end

  it 'keeps the same permitted protocol cohort in list quality denominator and metadata CSV' do
    unlinked_record
    number = ticket.id.to_s
    role.update!(permissions: role.permissions + ['jrc_contact_center_reports'])
    get path, headers: headers, params: { ticket_protocol: number }
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    get "#{path}/quality_report", headers: headers, params: { ticket_protocol: number }
    expect(response.parsed_body.fetch('quality_summary')).to include('universe' => 1, 'analyzed' => 0)
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/reports/recordings/export", headers: headers, params: { ticket_protocol: number }
    expect(response).to have_http_status(:ok)
    expect(CSV.parse(response.body).drop(1).map(&:first)).to eq([record.id.to_s])
    expect(response.headers.fetch('X-Content-SHA256')).to eq(Digest::SHA256.hexdigest(response.body))
  end

  it 'uses immutable explicit origins after a mapping change without rewriting the call or inventing a new link' do
    number = ticket.id.to_s
    original = source_call.attributes
    business.update!(settings: business.settings.except('service_desk_unit_id'))
    get path, headers: headers, params: { ticket_protocol: number }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([record.id.to_s])
    expect(source_call.reload.attributes).to eq(original)
    expect(JrcServiceDesk::Ticket.where(account: account).count).to eq(1)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  filter_endpoints = %w[recordings recordings/quality_report].freeze
  [false, [], { 'id' => '1' }, '9223372036854775808'].each do |value|
    it "rejects malformed protocol #{value.inspect} without broadening the list or quality cohort" do
      filter_endpoints.each do |endpoint|
        get "/api/v1/accounts/#{account.id}/jrc_contact_center/#{endpoint}", headers: headers,
                                                                             params: { ticket_protocol: value }, as: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body.fetch('error')).to eq('invalid_recording_filter')
      end
    end
  end
end
