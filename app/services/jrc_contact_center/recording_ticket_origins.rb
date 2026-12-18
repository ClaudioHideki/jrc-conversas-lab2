# frozen_string_literal: true

# Reuse explicit immutable manual origins and authorized native automation
# receipts. A same-contact Ticket or an arbitrary event is not a recording link.
class JrcContactCenter::RecordingTicketOrigins
  def initialize(account:, member:)
    @account = account
    @member = member
  end

  def manual_ticket_ids(record, call)
    origin = { recording_origin: { schema_version: 1, recording_id: record.id, call_session_id: call.id,
                                   call_id: call.external_session_id } }
    events.where('data @> ?::jsonb', origin.to_json).select(:ticket_id)
  end

  def ticket_ids(record, call)
    calls = JrcContactCenter::CallSession.where(account: @account, id: call.id)
    tickets = JrcServiceDesk::Ticket.where(account: @account)
    tickets.where(id: manual_ticket_ids(record, call)).or(tickets.where(id: typed_executions(calls).select(:target_id))).select(:id)
  end

  def filter(relation, calls:, tickets:)
    recordings = relation.klass.arel_table
    sessions = calls.klass.arel_table
    manual = events.where(ticket_id: tickets.select(:id)).where(<<~SQL.squish)
      data @> jsonb_build_object('recording_origin', jsonb_build_object(
        'schema_version', 1, 'recording_id', telephony_call_records.id,
        'call_session_id', jrc_contact_center_call_sessions.id,
        'call_id', jrc_contact_center_call_sessions.external_session_id))
    SQL
    matching = calls.where(sessions[:external_session_id].eq(recordings[:external_unique_id])).where(manual.arel.exists)
    relation.where(matching.arel.exists).or(relation.where(external_unique_id: automated_calls(calls, tickets).select(:external_session_id)))
  end

  private

  def events
    JrcServiceDesk::TicketEvent.where(account: @account, event_type: 'creation_context_recorded')
  end

  def typed_executions(calls)
    reader = JrcContactCenter::RecordingActionTimelineOrigins.new(account: @account, member: @member, call: nil)
    origins = reader.for_calls(calls)
    JrcContactCenter::EndingDestinationExecution.where(account: @account, origin_id: origins.select(:id), target_type: 'JrcServiceDesk::Ticket')
  end

  def automated_calls(calls, tickets)
    receipts = typed_executions(calls).where(target_id: tickets.select(:id))
    origins = JrcContactCenter::EndingActionOrigin.where(account: @account, id: receipts.select(:origin_id))
    qualifications = JrcContactCenter::Qualification.where(account: @account,
                                                           id: origins.select(:source_qualification_id))
    calls.where(id: qualifications.select(:call_session_id))
  end
end
