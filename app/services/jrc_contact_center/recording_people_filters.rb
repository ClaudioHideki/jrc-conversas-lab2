# frozen_string_literal: true

# Read-only projections of the existing native calls and explicit current queue
# links. Filters can only narrow the recording relation supplied by its reader.
class JrcContactCenter::RecordingPeopleFilters
  def initialize(account:, member:, calls:)
    @account = account
    @member = member
    @calls = calls
  end

  def self.team_lookup_allowed?(context:)
    team_reader(context: context)
    true
  rescue Pundit::NotAuthorizedError
    false
  end

  def self.team_reader(context:)
    raise Pundit::NotAuthorizedError unless TeamPolicy.new(context, ::Team).index?

    reader = JrcContactCenter::TeamQueueLinks.new(context: context)
    reader.authorize!
    reader
  end

  def attendants(relation)
    calls = @calls.where(external_session_id: relation.reorder(nil).select(:external_unique_id))
    ids = calls.reorder(nil).select(Arel.sql("(#{last_attendant_query.to_sql})"))
    @account.account_users.where(id: ids)
  end

  def by_attendant(relation, id)
    # An opaque foreign/nonexistent ID has no matches, never membership metadata.
    members = @account.account_users.where(id: id).select(:id)
    calls = @calls.where("(#{last_attendant_query.to_sql}) IN (#{members.to_sql})")
    relation.where(external_unique_id: calls.select(:external_session_id))
  end

  def by_current_team(relation, id)
    context = { account: @account, account_user: @member, user: @member.user }
    # Reading a team/queue association retains the existing independent native
    # authority; recording access never becomes a configuration permission.
    team = self.class.team_reader(context: context).team(id)
    links = JrcContactCenter::TeamQueueLink.where(account: @account, team: team).select(:queue_id)
    calls = @calls.where(current_queue_id: links)
    relation.where(external_unique_id: calls.select(:external_session_id))
  end

  private

  def last_attendant_query
    legs = JrcContactCenter::CallLeg.arel_table
    sessions = JrcContactCenter::CallSession.arel_table
    JrcContactCenter::CallLeg.where(account: @account).where(legs[:call_session_id].eq(sessions[:id]))
                             .where.not(account_user_id: nil).order(JrcContactCenter::CallLeg::ATTENDANT_ORDER)
                             .select(:account_user_id).limit(1)
  end
end
