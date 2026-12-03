# frozen_string_literal: true

# Reuses both native scopes. Similar phone numbers or provider aliases never establish a recording's origin.
class JrcContactCenter::RecordedCalls
  RESULT_FILTERS = {
    'direction' => (Pabx::Contract::DIRECTIONS.values + ['unknown']).uniq.freeze,
    'status' => (Pabx::Contract::STATUSES.values + ['unknown']).uniq.freeze
  }.freeze
  attr_reader :period

  def initialize(account:, member:)
    @account = account
    @member = member
    context = { account: account, account_user: member, user: member.user }
    @access = JrcContactCenter::AccessScope.new(user_context: context)
  end

  def records
    authorize!(:view)
    native = Pabx::Access.new(account: @account, user: @member.user).records
    matching = calls.where(
      JrcContactCenter::CallSession.arel_table[:external_session_id].eq(native.klass.arel_table[:external_unique_id])
    )
    native.where(has_recording: true).where(matching.arel.exists)
  end

  def calls
    @access.call_sessions.where(provider: Pabx::Settings::PROVIDER).where.not(external_session_id: nil)
  end

  def find(id, action: :view)
    authorize!(action)
    record = records.find(id)
    [record, calls.find_by!(external_session_id: record.external_unique_id)]
  end

  def filtered(params)
    @period = period_for(params)
    relation = records.where(started_at: @period)
    relation = with_customer_filter(relation, params)
    relation = with_people_filters(relation, params)
    unless filter_missing?(params[:ticket_protocol])
      filter = JrcContactCenter::RecordingTicketFilter.new(account: @account, member: @member, calls: calls)
      relation = filter.call(relation, params[:ticket_protocol])
    end
    relation = with_result_filters(with_operating_filters(relation, params), params)
    search(relation, params[:q]).order(started_at: :desc, id: :desc)
  end

  # Aggregate the same authorized, filtered relation before pagination. Missing
  # or invalid durations remain unknown; a recorded zero is a real measurement.
  def period_summary(relation, total:)
    measured = relation.reorder(nil).where('duration_seconds >= 0')
    count, seconds = measured.pick(Arel.sql('COUNT(*)'), Arel.sql('SUM(duration_seconds)')) || [0, nil]
    { total: total, duration_measured_count: count, duration_missing_count: total - count,
      duration_seconds: count.positive? ? seconds : nil, duration_unit: 'seconds' }
  end

  def attendants(params)
    identifier!(params[:attendant_id]) unless filter_missing?(params[:attendant_id])
    people_filters.attendants(filtered(params.except(:q, :attendant_id)))
  end

  def with_operating_filters(relation, params)
    %w[unit queue].each do |kind|
      next if filter_missing?(params["#{kind}_id"])

      scope = @access.public_send("#{kind}s")
      id = scope.find(identifier!(params["#{kind}_id"])).id
      matching = calls.where("current_#{kind}_id" => id).select(:external_session_id)
      relation = relation.where(external_unique_id: matching)
    end
    relation
  end

  def search(relation, value)
    query = value.to_s.strip.first(100)
    return relation if query.blank?

    escaped = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
    relation.where('external_unique_id ILIKE :q OR caller ILIKE :q OR callee ILIKE :q', q: escaped)
  end

  def present(record)
    call = calls.find_by!(external_session_id: record.external_unique_id)
    verify_links!(call)

    settings = Pabx::Settings.new(@account.telephony_integration)
    record.public_payload(settings: settings).merge(
      id: record.id.to_s, call_session_id: call.id.to_s, unit_id: call.current_unit_id&.to_s, queue_id: call.current_queue_id&.to_s,
      unit_name: call.current_unit&.name, queue_name: call.current_queue&.name, attendant: last_attendant(call)
    )
  end

  private

  def last_attendant(call)
    leg = call.legs.where(account: @account).where.not(account_user_id: nil).order(JrcContactCenter::CallLeg::ATTENDANT_ORDER).first
    member = leg&.account_user
    return nil unless member && member.account_id == @account.id

    { id: member.id.to_s, name: member.user.name }
  end

  def people_filters
    JrcContactCenter::RecordingPeopleFilters.new(account: @account, member: @member, calls: calls)
  end

  def with_people_filters(relation, params)
    filters = people_filters
    relation = filters.by_attendant(relation, identifier!(params[:attendant_id])) unless filter_missing?(params[:attendant_id])
    relation = filters.by_current_team(relation, identifier!(params[:team_id])) unless filter_missing?(params[:team_id])
    relation
  end

  def verify_links!(call)
    links = [call.current_unit, call.current_queue].compact
    raise ActiveRecord::RecordNotFound unless links.all? { |link| link.account_id == @account.id }
  end

  def authorize!(action)
    allowed = @access.policy.public_send("recordings_#{action}?") && @member.user.active_for_authentication?
    raise Pundit::NotAuthorizedError unless allowed
  end

  def with_customer_filter(relation, params)
    unless filter_missing?(params[:contact_id])
      contact = JrcCustomers::ContactDirectory.new(account: @account, actor: @member.user).find(identifier!(params[:contact_id]))
      matching = calls.where(contact_id: contact.id).select(:external_session_id)
      relation = relation.where(external_unique_id: matching)
    end
    return relation if filter_missing?(params[:customer_company_id])

    filter = JrcContactCenter::RecordingCompanyFilter.new(account: @account, member: @member, calls: calls)
    filter.call(relation, identifier!(params[:customer_company_id]))
  end

  def with_result_filters(relation, params)
    RESULT_FILTERS.each do |field, allowed|
      value = params[field]
      next if value.nil? || value == ''

      raise JrcContactCenter::OperationError, 'invalid_recording_filter' unless value.is_a?(String) && allowed.include?(value)

      relation = relation.where(field => value)
    end
    relation
  end

  def identifier!(value)
    valid = (value.is_a?(String) || value.is_a?(Integer)) && value.to_s.match?(/\A[1-9][0-9]{0,18}\z/)
    raise JrcContactCenter::OperationError, 'invalid_recording_filter' unless valid && value.to_i <= 9_223_372_036_854_775_807

    value
  end

  # false, arrays and objects are supplied invalid values, never default scope.
  def filter_missing?(value)
    value.nil? || value == ''
  end

  def period_for(params)
    last = filter_missing?(params[:to]) ? Time.zone.today : Date.iso8601(params[:to].to_s)
    first = filter_missing?(params[:from]) ? last - 6 : Date.iso8601(params[:from].to_s)
    raise ArgumentError, 'invalid recording period' if first > last || (last - first).to_i >= 31

    first.in_time_zone.beginning_of_day..last.in_time_zone.end_of_day
  end
end
