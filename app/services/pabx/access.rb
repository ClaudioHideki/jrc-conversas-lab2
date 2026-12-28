# Reads use the same personal native SIP-to-user association as the legacy history.
class Pabx::Access
  MAX_PER_PAGE = 100

  def initialize(account:, user:)
    @account = account
    @user = user
  end

  def records
    member = @account.account_users.find_by(user_id: @user.id)
    raise Pabx::Error, 'FORBIDDEN' if JrcContactCenter::ModuleAccess.blocked?(member, 'pabx')

    integration = @account.telephony_integration
    credential = @account.sip_credentials.find_by!(user: @user)
    settings = Pabx::Settings.new(integration) if integration
    raise Pabx::Error, 'FORBIDDEN' unless settings&.enabled? && credential.history_available?(integration)
    raise ActiveRecord::RecordNotFound unless @account.users.exists?(id: @user.id)
    state = integration.pabx_sync_state
    if state['last_error'] == 'TENANT_MISMATCH' || state.dig('diagnostic', 'tenant_compatible') == false
      raise Pabx::Error, 'TENANT_MISMATCH'
    end

    TelephonyCallRecord.where(account: @account, provider: Pabx::Settings::PROVIDER,
                             external_tenant: settings.data.fetch('expected_tenant').to_s, extension: credential.history_extension)
                       .where(started_at: credential.history_authorized_at..)
  end

  def history(period:, filters:, supervised: false)
    @filters = filters
    relation = history_period(period)
    relation = report_filters(relation, supervised)
    relation = filter_history(relation)
    page = [@filters.fetch(:page, 1).to_i, 1].max
    per_page = @filters.fetch(:per_page, 30).to_i.clamp(1, MAX_PER_PAGE)
    calls = history_calls(relation, page, per_page, supervised)
    history_payload(relation, calls, page, per_page, period)
  end

  private

  def history_period(period)
    zone = Time.find_zone!(@filters[:time_zone].presence || 'UTC')
    records.where(started_at: period.first.in_time_zone(zone).beginning_of_day..period.last.in_time_zone(zone).end_of_day)
           .order(started_at: :desc, id: :desc)
  end

  def report_filters(relation, supervised)
    relation = report_source(relation)
    relation = relation.where(report_queue: unit_queues) if @filters[:unit_id].present?
    relation = relation.where(has_recording: @filters[:recorded] == 'yes') if !supervised && %w[yes no].include?(@filters[:recorded])
    filter_duration(relation)
  end

  def report_source(relation)
    relation = relation.where(report_did: @filters[:did].to_s) if @filters[:did].present?
    relation = relation.where(extension: @filters[:report_extension].to_s) if @filters[:report_extension].present?
    relation = relation.where(report_queue: @filters[:queue_id].to_s) if @filters[:queue_id].present?
    relation
  end

  def unit_queues
    return [] unless @filters[:unit_id].to_s.match?(/\A[1-9]\d{0,17}\z/)

    member = @account.account_users.find_by!(user: @user)
    scope = JrcContactCenter::OrganizationalScope.new(account: @account, account_user: member)
    units = scope.units.where(id: @filters[:unit_id]).select(:id)
    queues = JrcContactCenter::Queue.where(account: @account, unit_id: units, service_kind: 'voice')
    queues.pluck(:external_ref).filter_map { |ref| ref.to_s[/\Abrd:queue:([1-9]\d{0,14})\z/, 1] }
  end

  def filter_duration(relation)
    %i[min_seconds max_seconds].each do |key|
      next if @filters[key].blank?

      raise Pabx::Error, 'INVALID_DURATION' unless @filters[key].to_s.match?(/\A\d{1,8}\z/)

      value = @filters[key].to_i
      relation = relation.where(duration_seconds: key == :min_seconds ? (value..) : (..value))
    end
    relation
  end

  def filter_history(relation)
    relation = relation.where(direction: @filters[:direction]) if @filters[:direction].present?
    return relation.where(direction: 'inbound', status: 'unanswered') if @filters[:status] == 'missed'

    @filters[:status].present? ? relation.where(status: @filters[:status]) : relation
  end

  def history_calls(relation, page, per_page, supervised)
    settings = Pabx::Settings.new(@account.telephony_integration)
    relation.offset((page - 1) * per_page).limit(per_page).map do |record|
      payload = record.public_payload(settings: settings)
      supervised ? payload.except(:has_recording, :recording_state) : payload
    end
  end

  def history_payload(relation, calls, page, per_page, period)
    integration = @account.telephony_integration
    credential = @account.sip_credentials.find_by!(user: @user)
    total = relation.count
    {
      calls: calls, count: total, page: page, per_page: per_page,
      summary: { total: total, answered: relation.where(status: 'answered').count,
                 unanswered: relation.where(status: 'unanswered').count },
      extension: credential.history_extension, provider: Pabx::Settings::PROVIDER,
      sync: integration.pabx_sync_state.except('diagnostic'),
      fetched_at: Time.current.iso8601, start_date: period.first.iso8601, end_date: period.last.iso8601
    }
  end
end
