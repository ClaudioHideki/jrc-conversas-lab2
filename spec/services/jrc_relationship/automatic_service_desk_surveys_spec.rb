require 'rails_helper'
require Rails.root.join('db/migrate/20261209180000_enable_direct_surveys_for_jrc_unit')

RSpec.describe 'Automatic Service Desk survey delivery' do
  include_context 'JRC Service Desk domain'
  include JrcServiceDeskLifecycleFixtures
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:inbox) { create(:inbox, :with_email, account: sd_account) }
  let(:settings) { JrcServiceDesk::AutomaticSurveySettings.new(sd_context, sd_unit.id) }
  let(:wa_inbox) { create(:inbox, account: sd_account, channel: create(:channel_whatsapp, account: sd_account)) }

  before do
    sd_as_admin!
    sd_account.enable_features!('jrc_customer_master', 'jrc_relationship')
    JrcRelationship::Configuration.create!(account: sd_account, rules: { survey_automation_enabled: true })
    sd_contact.update!(email: 'requester@surveys.invalid', phone_number: '+5511987654321', custom_attributes: { 'survey_consent' => true })
    lc_publish
  end

  around do |example|
    with_modified_env FRONTEND_URL: 'https://surveys.invalid', SMTP_ADDRESS: 'smtp.surveys.invalid' do
      example.run
    end
  end

  def publish!(channel: 'email', inbox_ids: { 'email' => inbox.id })
    settings.save!('enabled' => true, 'channel' => channel, 'inbox_ids' => inbox_ids, 'version' => settings.present[:version])
  end

  def close!(ticket)
    lc_execute(ticket, 'resolve')
    transition = lc_execute(ticket, 'close')
    ticket.ticket_events.where(event_type: 'lifecycle_transitioned').find_by!("data->>'transition_id' = ?", transition.id.to_s)
  end

  def evaluate(event)
    JrcRelationship::SurveyEngine.evaluate_service_desk_closure(event)
  end

  def dispatch(survey)
    JrcRelationship::SurveyDispatchJob.perform_now(survey.id)
    Message.find(survey.reload.metadata.fetch('sent_message_id'))
  end

  def confirm_send(message)
    JrcRelationship::SurveyMessageExecution.new(message).perform do
      message.update!(source_id: "synthetic-receipt-#{message.id}")
    end
  end

  it 'enqueues after confirmed closure and creates a native reply immediately, without requiring an executor' do
    publish!
    ticket = sd_ticket
    expect { @event = close!(ticket) }.to have_enqueued_job(JrcRelationship::SurveyClosureJob).with(
      'JrcServiceDesk::Ticket', ticket.id, nil, kind_of(Integer)
    ).at(:no_wait)
    decision = nil
    expect { decision = evaluate(@event) }.to have_enqueued_job(JrcRelationship::SurveyDispatchJob).at(:no_wait)
    survey = decision.survey
    expect(survey).to have_attributes(automatic_service_desk: true, execution_member_id: nil, expires_at: nil)
    expect(survey.scheduled_at).to be_within(2.seconds).of(@event.created_at)

    message = dispatch(survey)
    expect(message).to have_attributes(sender_id: nil, inbox_id: inbox.id, message_type: 'outgoing')
    expect(message.conversation.contact_id).to eq(sd_contact.id)
    expect(message.content_attributes['to_emails']).to eq([sd_contact.email])
    expect(message.content).to include('https://surveys.invalid/jrc/relacionamento/pesquisas/')
    confirm_send(message)
    expect(survey.reload).to have_attributes(status: 'sent', provider_id: "synthetic-receipt-#{message.id}")
  end

  it 'records one survey per committed closure cycle, including several calls from the same requester' do
    publish!
    first = sd_ticket
    event = close!(first)
    decision = evaluate(event)
    expect { evaluate(event) }.not_to change(JrcRelationship::Survey, :count)
    expect(evaluate(event)).to eq(decision)
    second = sd_ticket
    expect { evaluate(close!(second)) }.to change(JrcRelationship::Survey, :count).by(1)
    lc_execute(first, 'reopen')
    expect { evaluate(close!(first)) }.to change(JrcRelationship::Survey, :count).by(1)
    expect(JrcRelationship::Survey.where(account: sd_account).pluck(:cycle_key).uniq.size).to eq(3)
  end

  it 'does not redirect a queued closure to a newly assigned requester' do
    publish!
    ticket = sd_ticket
    event = close!(ticket)
    other = create(:contact, account: sd_account, custom_attributes: { 'survey_consent' => true })
    ticket.reload.update!(requester: other)
    expect(evaluate(event)).to have_attributes(reason: 'recipient_changed', survey_id: nil)
  end

  it 'uses the native agent closing permission with an independent service principal' do
    publish!
    sd_account_user.update!(role: :agent)
    event = close!(sd_ticket(assignee_membership: sd_membership))
    expect(evaluate(event).survey).to have_attributes(execution_member_id: nil, agent_id: sd_user.id)
    expect { JrcServiceDesk::AutomaticSurveySettings.new(sd_context, sd_unit.id) }.to raise_error(Pundit::NotAuthorizedError)
  end

  it 'does not enroll historical or rolled back closures and safely recovers a committed queue event' do
    old = close!(sd_ticket)
    publish!
    expect(evaluate(old)).to be_nil
    rolled_back = sd_ticket
    expect do
      JrcServiceDesk::Ticket.transaction(requires_new: true) do
        close!(rolled_back)
        raise ActiveRecord::Rollback
      end
    end.not_to have_enqueued_job(JrcRelationship::SurveyClosureJob)
    event = close!(sd_ticket)
    expect { described_engine_recovery }.to change(JrcRelationship::Survey, :count).by(1)
    expect { described_engine_recovery }.not_to change(JrcRelationship::Survey, :count)
    expect(evaluate(event).survey).to be_present
  end

  def described_engine_recovery
    JrcRelationship::SurveyEventRecovery.new(sd_account).call
  end

  it 'enforces company approval, contact opposition and channel preferences' do
    company = sd_account.master_companies.create!(name: 'Example customers', person_kind: 'organization')
    sd_contact.update!(company_id: company.id, custom_attributes: {})
    settings.save_policy!(company.id, 'transactional' => true, 'approval_reference' => 'Synthetic privacy review 123')
    publish!
    expect(evaluate(close!(sd_ticket)).survey).to be_present

    sd_contact.update!(custom_attributes: { 'survey_consent' => false })
    expect(evaluate(close!(sd_ticket)).reason).to eq('contact_opted_out')
    sd_contact.update!(custom_attributes: { 'survey_consent' => true, 'service_desk_notification_channels' => ['whatsapp'] })
    survey = evaluate(close!(sd_ticket)).survey
    JrcRelationship::SurveyDispatchJob.perform_now(survey.id)
    expect(survey.reload).to have_attributes(status: 'blocked', failure_code: 'channel_unavailable')
  end

  it 'retains the legacy unit flag but enforces individual consent and recorded opt-outs' do
    sd_contact.update!(custom_attributes: {})
    publish!
    expect(evaluate(close!(sd_ticket)).reason).to eq('consent_missing')

    allow(JrcServiceDesk::Unit).to receive(:find_by).and_call_original
    allow(JrcServiceDesk::Unit).to receive(:find_by).with(id: 1, account_id: 1, name: 'JRC', active: true).and_return(sd_unit)
    EnableDirectSurveysForJrcUnit.new.up
    rule = EnableDirectSurveysForJrcUnit::SurveyRule.find_by!(account_id: sd_account.id, automatic_unit_id: sd_unit.id, active: true)
    expect(rule.settings.dig('automatic_service_desk', 'require_contact_consent')).to be(false)
    expect(settings.present).to include(channel: 'auto', require_contact_consent: true)
    expect(evaluate(close!(sd_ticket)).reason).to eq('consent_missing')

    sd_contact.update!(custom_attributes: { 'survey_consent' => true })
    survey = evaluate(close!(sd_ticket)).survey
    expect(dispatch(survey).inbox_id).to eq(inbox.id)

    sd_contact.update!(custom_attributes: { 'survey_consent' => false })
    expect(evaluate(close!(sd_ticket)).reason).to eq('contact_opted_out')
    sd_contact.update!(custom_attributes: { 'survey_opt_out' => true })
    expect(evaluate(close!(sd_ticket)).reason).to eq('contact_opted_out')
  end

  it 'prefers WhatsApp over the linked email inbox and falls back when the reply window closes' do
    stub_request(:post, 'https://waba.360dialog.io/v1/configs/webhook').to_return(status: 200, body: '{}', headers: { 'Content-Type' => 'application/json' })
    stub_request(:get, 'https://waba.360dialog.io/v1/configs/templates').to_return(status: 200, body: '{"waba_templates":[]}',
                                                                                 headers: { 'Content-Type' => 'application/json' })
    publish!(channel: 'auto', inbox_ids: { 'email' => inbox.id, 'whatsapp' => wa_inbox.id })
    ticket = sd_ticket
    binding = wa_inbox.contact_inboxes.create!(contact: sd_contact, source_id: sd_contact.phone_number.delete_prefix('+'))
    conversation = create(:conversation, account: sd_account, contact: sd_contact, inbox: wa_inbox, contact_inbox: binding)
    create(:message, account: sd_account, conversation: conversation, sender: sd_contact, message_type: :incoming)
    email = create(:conversation, account: sd_account, contact: sd_contact, inbox: inbox)
    JrcServiceDesk::LinkConversationService.new(user_context: sd_context).call(ticket_id: ticket.id, conversation_id: email.id)
    message = dispatch(evaluate(close!(ticket)).survey)
    expect(message.conversation_id).to eq(conversation.id)

    conversation.messages.incoming.update_all(created_at: 3.days.ago)
    second = dispatch(evaluate(close!(sd_ticket)).survey)
    expect(second.inbox_id).to eq(inbox.id)
  end

  it 'does not duplicate a native delivery after an ambiguous provider result' do
    publish!
    survey = evaluate(close!(sd_ticket)).survey
    message = dispatch(survey)
    JrcRelationship::SurveyMessageExecution.new(message).perform { raise IOError, 'Synthetic unknown provider result' }
    expect(survey.reload.status).to eq('unknown')
    expect { JrcRelationship::SurveyDispatchJob.perform_now(survey.id) }.not_to change(Message, :count)
    expect { settings.retry!(survey.id) }.to raise_error(ArgumentError)
  end

  it 'sends the survey through the native mailer using the sealed address even after a later conversation reply' do
    publish!
    survey = evaluate(close!(sd_ticket)).survey
    message = dispatch(survey)
    Messages::MessageBuilder.new(sd_user, message.conversation, content: 'Unrelated reply',
      to_emails: 'another@surveys.invalid', cc_emails: 'copy@surveys.invalid').perform

    mail = ConversationReplyMailer.with(account: sd_account).email_reply(message).message
    expect(mail.to).to eq([sd_contact.email])
    expect(mail.cc).to be_blank
    expect(mail.bcc).to be_blank
    expect(mail.body.encoded).not_to include('Unrelated reply')
  ensure
    Current.reset
  end

  it 'reports feedback to the agent who closed the ticket when another agent was assigned' do
    publish!
    assignee = create(:account_user, account: sd_account, role: :agent)
    assignee_membership = create(:jrc_sd_membership, unit: sd_unit, account_user: assignee)
    ticket = sd_ticket(assignee_membership: assignee_membership)
    survey = evaluate(close!(ticket)).survey
    confirm_send(dispatch(survey))
    JrcRelationship::SurveyResponse.new(survey.reload).call(answers: { score: 5 }, comment: 'Synthetic feedback')
    decision = JrcRelationship::SurveyDispatchDecision.find_by!(survey: survey)
    decision.dup.tap do |duplicate|
      duplicate.assign_attributes(closure_event_id: nil, evaluation_key: "duplicate:#{survey.id}")
      duplicate.save!
    end
    sd_account_user.update!(role: :agent, jrc_relationship_withdrawn_at: Time.current)
    filters = { unit_id: sd_unit.id, period_basis: 'cohort', closed_by_me: 'true' }
    query = JrcServiceDesk::SurveyReportQuery.new(user_context: sd_context, parameters: filters)
    summary = query.summary
    expect(summary).to include(response_count: 1, csat: 5.0, satisfaction_percent: 100.0)
    expect(summary.fetch(:delivery)).to include(eligible_count: 1, sent_count: 1, response_rate: 100.0, untracked_count: 0)
    expect(query.responses.pluck(:comment)).to eq(['Synthetic feedback'])
    expect(query.breakdowns.fetch(:agents).pluck(:id)).to eq([assignee.user_id.to_s])
    assignee_context = { account: sd_account, user: assignee.user, account_user: assignee }
    assigned_query = JrcServiceDesk::SurveyReportQuery.new(user_context: assignee_context, parameters: filters)
    expect(assigned_query.responses).to be_empty
    general_query = JrcServiceDesk::SurveyReportQuery.new(user_context: assignee_context, parameters: filters.except(:closed_by_me))
    expect(general_query.responses.pluck(:id)).to eq([survey.id.to_s])
  end

  [7, 30, 90].each do |days|
    it "accepts one response after #{days} days" do
      publish!
      survey = evaluate(close!(sd_ticket)).survey
      confirm_send(dispatch(survey))
      travel days.days do
        response = JrcRelationship::SurveyResponse.new(survey.reload)
        response.call(answers: { score: 5 }, comment: 'Synthetic feedback')
        expect(survey.reload).to have_attributes(score: 5, status: 'responded', expires_at: nil)
        expect { response.call(answers: { score: 1 }) }.to raise_error(ArgumentError)
      end
    end
  end

  it 'revokes an unanswered link and rejects a second tenant at settings and report boundaries' do
    publish!
    survey = evaluate(close!(sd_ticket)).survey
    confirm_send(dispatch(survey))
    settings.revoke!(survey.id)
    expect(survey.reload).to be_closed_for_response
    expect { JrcRelationship::SurveyResponse.new(survey).call(answers: { score: 5 }) }.to raise_error(ArgumentError)
    expect do
      JrcServiceDesk::SurveyReportQuery.new(user_context: sd_context, parameters: { unit_id: sd_foreign_unit.id })
    end.to raise_error(ActiveRecord::RecordNotFound)
  end
end
