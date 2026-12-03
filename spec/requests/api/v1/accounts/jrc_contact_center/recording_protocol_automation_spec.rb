# frozen_string_literal: true

require 'rails_helper'

# Real immutable native execution and Ticket; no forged success receipt. This
# proves internal SQL linkage, not external PABX history synchronization.
RSpec.describe 'Native recording protocol from a completed Service Desk automation' do
  self.use_transactional_tests = false
  include_context 'with native typed ending schema evidence'
  include_context 'with native ending attempt operators'
  include_context 'JRC Service Desk domain'

  let(:operator) { attempt_operator }
  let(:customer) { account.master_companies.create!(name: 'SYNTHETIC protocol customer') }
  let(:contact) { create(:contact, account: account, company_id: customer.id) }
  let(:sd_account) { account }
  let(:sd_user) { operator.user }
  let(:sd_account_user) { operator }
  let(:sd_contact) { contact }
  let(:typed_mode) { 'automatic' }
  let(:typed_version) do
    publish_typed_schema_definition('actions' => [{ 'kind' => 'service_desk', 'parameters' => {
                                      'unit_id' => sd_unit.id.to_s, 'service_id' => nil,
                                      'attributes' => { 'title' => 'SYNTHETIC automated protocol', 'description' => 'SYNTHETIC private protocol description',
                                                        'status_id' => sd_status.id.to_s, 'priority_id' => sd_priority.id.to_s }
                                    } }])
  end
  let(:typed_origin) do
    call = new_origin_source_call
    call.update!(provider: Pabx::Settings::PROVIDER, external_session_id: "synthetic-protocol-#{call.id}", contact: contact, company: customer)
    JrcContactCenter::CallLeg.create!(account: account, call_session: call, account_user: operator, queue: queue,
                                      direction: 'inbound', status: 'connected', started_at: call.started_at, answered_at: call.answered_at)
    call.update!(status: 'ended', ended_at: Time.current)
    row = JrcContactCenter::Qualification.find_by!(account: account, account_user: operator, call_session: call)
    JrcContactCenter::QualificationManager.new(account: account, member: operator).complete!(
      row, { reason_code: 'SYNTHETIC_ORIGIN_REASON', outcome_code: 'completed' }
    )
    JrcContactCenter::EndingActionOrigin.find_by!(account: account, source_qualification_id: row.id)
  end

  around do |example|
    config = ApplicationRecord.connection_db_config
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config.configuration_hash[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Owned committed protocol automation database required' unless owned && !ApplicationRecord.connection.transaction_open?

    example.run
  end

  before do
    account.enable_features!('jrc_customer_master')
    business.update!(settings: business.settings.merge('service_desk_unit_id' => sd_unit.id.to_s))
  end

  it 'filters the authorized source through its real typed execution without fabricating a manual recording origin' do
    typed_version
    attempt = JrcContactCenter::EndingDestinationAttempt.create!(account: account, origin: typed_origin, actor_account_user_id: operator.id,
                                                                 rule_code: 'SYNTHETIC_ORIGIN_RULE', destination_kind: 'service_desk',
                                                                 request_key: SecureRandom.uuid)
    result = JrcContactCenter::EndingActions::ExecuteDestinationAttempt.new(account: account, attempt_id: attempt.id).call
    expect(result).to have_attributes(outcome: 'succeeded', result_code: 'completed')
    call = JrcContactCenter::Qualification.find(typed_origin.source_qualification_id).call_session
    record = TelephonyCallRecord.create!(account: account, provider: Pabx::Settings::PROVIDER, external_tenant: '8', extension: '1410',
                                         external_unique_id: call.external_session_id, synced_at: Time.current,
                                         started_at: call.started_at, direction: 'inbound', status: 'answered', has_recording: true)
    context = { account: account, account_user: operator, user: operator.user }
    calls = JrcContactCenter::AccessScope.new(user_context: context).call_sessions
    tickets = JrcServiceDesk::TicketQuery.new(user_context: context,
                                              scope: JrcServiceDesk::Ticket.where(id: attempt.reload.execution.target_id)).relation
    reader = JrcContactCenter::RecordingTicketOrigins.new(account: account, member: operator)
    expect(reader.manual_ticket_ids(record, call)).to be_empty
    expect(reader.ticket_ids(record, call).pluck(:id)).to eq(tickets.pluck(:id))
    cohort = reader.filter(TelephonyCallRecord.where(account: account), calls: calls, tickets: tickets)
    expect(cohort.pluck(:id)).to eq([record.id])
    expect(JrcServiceDesk::Ticket.where(account: account, requester: contact).count).to eq(1)
    expect(JrcContactCenter::EndingDestinationExecution.where(account: account).count).to eq(1)
    grant = JrcContactCenter::AccessGrant.find_or_initialize_by(account: account, account_user: operator)
    grant.update!(eligible: false)
    expect(reader.ticket_ids(record, call)).to be_empty
  end
end
