# frozen_string_literal: true

# Called inside QualityReviewSource's current-recording authority transaction.
# Mirrors RecordingEndingContext / HistoryContext: another agent's attendance
# requires both full scope and audit authority, never configuration authority.
class JrcContactCenter::RecordingActionTimelineOrigins
  def initialize(account:, member:, call:)
    @account = account
    @member = member
    @call = call
  end

  def call(required: false)
    context = { account: @account, account_user: @member, user: @member.user }
    access = JrcContactCenter::AccessScope.new(user_context: context)
    audit = access.full_access? && access.policy.audit?
    allowed = audit || access.policy.operate?
    raise Pundit::NotAuthorizedError if required && !allowed

    origins = JrcContactCenter::EndingActionOrigin.where(account: @account)
    return origins.none unless allowed

    access.call_sessions.find(@call.id)
    rows = JrcContactCenter::Qualification.where(account: @account, call_session: @call)
    rows = rows.where(account_user: @member) unless audit
    origins.where(source_qualification_id: rows.select(:id))
  end
end
