require 'rails_helper'

RSpec.describe 'Concurrent automatic Service Desk survey enrollment', :sd_concurrency do
  self.use_transactional_tests = false
  include_context 'JRC Service Desk domain'
  include JrcServiceDeskConcurrency
  include JrcServiceDeskLifecycleFixtures

  it 'enrolls two simultaneous closures for the same requester and only one enrollment per retried event' do
    sd_as_admin!
    sd_account.enable_features!('jrc_customer_master', 'jrc_relationship')
    sd_contact.update!(email: 'requester@surveys.invalid', custom_attributes: { 'survey_consent' => true })
    inbox = create(:inbox, :with_email, account: sd_account)
    JrcRelationship::Configuration.create!(account: sd_account, rules: { survey_automation_enabled: true })
    JrcServiceDesk::AutomaticSurveySettings.new(sd_context, sd_unit.id).save!(
      'enabled' => true, 'channel' => 'email', 'inbox_ids' => { 'email' => inbox.id }, 'version' => 0
    )
    lc_publish
    events = 2.times.map do
      ticket = sd_ticket
      lc_execute(ticket, 'resolve')
      transition = lc_execute(ticket, 'close')
      ticket.ticket_events.where(event_type: 'lifecycle_transitioned').find_by!("data->>'transition_id' = ?", transition.id.to_s)
    end

    outcomes = concurrently((events + [events.first]).map do |event|
      -> { JrcRelationship::SurveyEngine.evaluate_service_desk_closure(JrcServiceDesk::TicketEvent.find(event.id)) }
    end)

    expect(outcomes).to all(be_a(JrcRelationship::SurveyDispatchDecision))
    expect(outcomes.map(&:survey_id).uniq.size).to eq(2)
    expect(JrcRelationship::Survey.where(account: sd_account).count).to eq(2)
  end
end
