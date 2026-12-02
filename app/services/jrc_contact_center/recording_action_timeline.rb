# frozen_string_literal: true

# A read projection over the existing stores, never a new action ledger. Each
# source is paged independently so failures and partial coverage stay visible.
class JrcContactCenter::RecordingActionTimeline
  SOURCES = %w[analysis reviews tasks tickets relationship automations notifications].freeze
  PER_PAGE = 20

  def initialize(account:, member:, source:, page: 1)
    raise Pundit::NotAuthorizedError unless member && member.account_id == account.id
    raise ArgumentError unless SOURCES.include?(source)

    @account = account
    @member = member
    @source = source
    @page = JrcServiceDesk::Input.id(page)
    raise ArgumentError unless @page <= 1_000_000
  end

  def call(recording_id)
    reader = JrcContactCenter::QualityReviewSource.new(account: @account, member: @member, action: :recordings_listen)
    # The remote read remains outside the source-authority mutex, with the
    # reader's existing before/after authorization and identity verification.
    method = @source == 'analysis' ? :call : :with_record
    reader.public_send(method, recording_id) do |record, call, snapshot|
      @record = record
      @call = call
      result = @source == 'analysis' ? analysis(snapshot) : public_source
      identity.merge(result)
    end
  end

  private

  def context
    { account: @account, account_user: @member, user: @member.user }
  end

  def identity
    { contract_version: 1, account_id: @account.id.to_s, user_id: @member.user_id.to_s,
      recording_id: @record.id.to_s, call_session_id: @call.id.to_s, call_id: @call.external_session_id,
      source: @source, timezone: Time.zone.tzinfo.name,
      coverage: @source == 'analysis' ? 'latest_analysis_only' : 'authorized_native_events' }
  end

  def public_source
    return reviews if @source == 'reviews'
    return automations if @source == 'automations'
    return notifications if @source == 'notifications'

    JrcContactCenter::RecordingActionTimelineEvents.new(account: @account, member: @member, record: @record, call: @call,
                                                        page: @page).call(@source)
  end

  def notifications
    JrcContactCenter::RecordingNotificationTimeline.new(account: @account, member: @member, record: @record,
                                                        call: @call, page: @page).call
  end

  def analysis(snapshot)
    item = event("analysis:#{snapshot.sha256}", 'analysis', source_time(snapshot.data['created_at']),
                 { kind: 'service', id: nil, name: 'Nico' }, snapshot.data['id'].to_s)
    { items: @page == 1 ? [item] : [], meta: metadata(1) }
  end

  def source_time(value)
    value.is_a?(String) ? Time.iso8601(value).iso8601(6) : nil
  rescue ArgumentError
    nil
  end

  def reviews
    rows = JrcContactCenter::QualityReviewRevision.where(account: @account, recording: @record, call_session: @call)
    rows = JrcContactCenter::QualityReviewScope.new(context: context, relation: rows).call
    items = rows.order(created_at: :desc, id: :desc).offset((@page - 1) * PER_PAGE).limit(PER_PAGE).map do |row|
      event("review:#{row.id}", 'review', row.created_at.iso8601(6), author(row.actor_user_id), row.request_key)
    end
    { items: items, meta: metadata(rows.count) }
  end

  def automations
    origins = JrcContactCenter::RecordingActionTimelineOrigins.new(account: @account, member: @member, call: @call).call(required: true)
    result = JrcContactCenter::EndingActions::DestinationHistoryPage.new(account: @account, member: @member,
                                                                         origins: origins, page: @page).call
    result.merge(items: result.fetch(:items).map { |row| automation_event(row) })
  end

  def automation_event(row)
    item = event("automation:#{row.fetch(:id)}", 'automation_attempt', row.fetch(:queued_at),
                 { kind: 'service', id: nil, name: nil }, row.fetch(:request_id))
    current = target_state.call(row[:target])
    item = item.merge(native_event: row.fetch(:operation), outcome: row.fetch(:outcome),
                      result_code: row[:result_code], finished_at: row[:finished_at]).merge(current)
    return item unless current[:target] && row[:notification]

    notice = row.fetch(:notification).slice(:id, :state, :result_code, :attempt_count, :last_attempted_at, :delivered_at).merge(review: nil)
    item.merge(execution_id: row.fetch(:execution_id), notification: notice)
  end

  def target_state
    @target_state ||= JrcContactCenter::RecordingActionTimelineTarget.new(account: @account, member: @member)
  end

  def author(id)
    { kind: 'user', id: id.to_s, name: @account.users.find_by(id: id)&.name }
  end

  def event(id, type, time, actor, correlation)
    { id: id, event_type: type, native_event: type, occurred_at: time, actor: actor,
      correlation_id: correlation, target: nil, current: nil }
  end

  def metadata(total)
    { page: @page, per_page: PER_PAGE, total: total, pages: (total / PER_PAGE.to_f).ceil }
  end
end
