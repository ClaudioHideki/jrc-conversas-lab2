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
    access = access_scope
    scoped_origins(access, access.call_sessions.where(id: @call.id), required: required, call: @call)
  end

  def for_calls(calls)
    scoped_origins(access_scope, calls, required: false, call: nil)
  end

  private

  def access_scope
    context = { account: @account, account_user: @member, user: @member.user }
    JrcContactCenter::AccessScope.new(user_context: context)
  end

  def scoped_origins(access, calls, required:, call:)
    audit = access.full_access? && access.policy.audit?
    allowed = audit || access.policy.operate?
    raise Pundit::NotAuthorizedError if required && !allowed

    origins = JrcContactCenter::EndingActionOrigin.where(account: @account)
    return origins.none unless allowed

    access.call_sessions.find(call.id) if call
    scoped = access.call_sessions.where(id: calls.select(:id))
    origins.where(source_qualification_id: qualifications(scoped, audit: audit).select(:id))
  end

  def qualifications(calls, audit:)
    rows = JrcContactCenter::Qualification.where(account: @account, call_session_id: calls.select(:id))
    audit ? rows : rows.where(account_user: @member)
  end
end
