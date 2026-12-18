# frozen_string_literal: true

# The native protocol is TicketSearch's number, never a telephone/caller match.
class JrcContactCenter::RecordingTicketFilter
  def self.available?(context:)
    JrcContactCenter::ModulePolicy.new(context, :contact_center).recordings_listen? &&
      JrcServiceDesk::TicketPolicy.new(context, JrcServiceDesk::Ticket).index?
  end

  def initialize(account:, member:, calls:)
    @account = account
    @member = member
    @calls = calls
    @context = { account: account, account_user: member, user: member.user }
  end

  def call(relation, value)
    scalar = value.is_a?(String) || value.is_a?(Integer)
    identifier = JrcServiceDesk::TicketSearch.identifier(value) if scalar
    raise JrcContactCenter::OperationError, 'invalid_recording_filter' unless identifier
    raise Pundit::NotAuthorizedError unless self.class.available?(context: @context)

    tickets = JrcServiceDesk::TicketQuery.new(user_context: @context,
                                              scope: JrcServiceDesk::Ticket.where(account: @account, id: identifier)).relation
    JrcContactCenter::RecordingTicketOrigins.new(account: @account, member: @member)
                                            .filter(relation, calls: @calls, tickets: tickets)
  end
end
