class Api::V1::Accounts::CallHistoryController < Api::V1::Accounts::BaseController
  MAX_PERIOD_DAYS = 31
  MAX_PER_PAGE = Pabx::Access::MAX_PER_PAGE
  include CallHistoryRecordings

  def show
    show_history(Current.user)
  end

  def supervised
    authorize :contact_center, :supervise?, policy_class: JrcContactCenter::ModulePolicy
    raise Pabx::Error, 'FORBIDDEN' if restricted_history_supervision?

    member = JrcContactCenter::SupervisedAgents.new(account: Current.account, supervisor: Current.account_user)
                                               .relation.find(params[:member_id])
    response.headers['Cache-Control'] = 'private, no-store'
    show_history(member.user, supervised: true)
  end

  private def show_history(user, supervised: false)
    integration = Current.account.telephony_integration
    credential = Current.account.sip_credentials.find_by(user: user)
    return render_error(:history_disabled, :forbidden) unless credential&.history_available?(integration)
    return show_pabx(integration, credential, supervised: supervised) if Pabx::Settings.new(integration).enabled?

    show_hodu_history(integration, credential, supervised)
  rescue ArgumentError
    render_error(:invalid_period, :unprocessable_entity)
  rescue Hodupbx::CallHistoryService::Error => e
    render_error(e.code, status_for(e.code))
  end

  rescue_from Pabx::Error do |error|
    render json: { error: error.code, message: 'Histórico PABX indisponível. Verifique a configuração e o tenant no diagnóstico.' },
           status: { 'NOT_FOUND' => :not_found, 'RECORDING_UNAVAILABLE' => :not_found, 'FORBIDDEN' => :forbidden,
                     'RECORDING_FORBIDDEN' => :forbidden, 'EXPIRED' => :gone, 'TIMEOUT' => :gateway_timeout }
                     .fetch(error.code, :unprocessable_entity)
  end

  private

  def show_hodu_history(integration, credential, supervised)
    dates = date_range(integration)
    authority = history_authority(integration, credential)
    result = read_hodu_history(integration, credential, dates)
    validate_history_response!(integration, credential, authority, supervised)
    calls = present_hodu_calls(result[:calls], integration, credential, supervised)
    validate_history_response!(integration, credential, authority, supervised)
    render json: paginated_payload(calls, credential.history_extension, *dates)
  end

  def read_hodu_history(integration, credential, dates)
    Hodupbx::CallHistoryService.new(
      integration: integration, extension: credential.history_extension,
      start_date: dates.first, end_date: dates.last, authorized_since: credential.history_authorized_at
    ).call
  end

  def present_hodu_calls(rows, integration, credential, supervised)
    reference = Hodupbx::RecordingReference.new(integration, credential)
    calls = apply_filters(rows)
    calls = with_quality_analyses(calls) unless supervised
    calls.map do |call|
      token = reference.issue(call.except(:quality_analysis)) unless supervised
      call.except(:recording_url).merge(recording_reference: token, recording_state: token ? 'requestable' : 'unavailable')
    end
  end

  def validate_history_response!(integration, credential, authority, supervised)
    raise Pabx::Error, 'FORBIDDEN' unless current_history_authority?(integration, credential, authority)
    return unless supervised
    raise Pabx::Error, 'FORBIDDEN' if restricted_history_supervision?

    member = Current.account.account_users.find_by!(user: Current.user)
    allowed = JrcContactCenter::SupervisedAgents.new(account: Current.account, supervisor: member).relation
    raise Pabx::Error, 'FORBIDDEN' unless allowed.exists?(user_id: credential.user_id)
  rescue ActiveRecord::RecordNotFound
    raise Pabx::Error, 'FORBIDDEN'
  end

  def restricted_history_supervision?
    member = Current.account.account_users.find_by!(user: Current.user)
    JrcContactCenter::OrganizationalScope.new(account: Current.account, account_user: member).restricted?
  end

  def show_pabx(integration, credential, supervised:)
    period = date_range(integration)
    authority = history_authority(integration, credential)
    payload = Pabx::Access.new(account: Current.account, user: credential.user).history(
      period: period, filters: params, supervised: supervised
    )
    validate_history_response!(integration, credential, authority, supervised)
    response.headers['Cache-Control'] = 'private, no-store'
    allowed = !supervised && report_export?
    return render json: payload.merge(can_export: allowed) if params[:report_format].blank?

    raise Pabx::Error, 'FORBIDDEN' unless allowed && %w[csv xlsx].include?(params[:report_format])

    export_history(payload, integration, credential, authority)
  end

  def export_history(payload, integration, credential, authority)
    format = params[:report_format]
    export = Pabx::HistoryExport.new(payload.fetch(:calls))
    content = format == 'csv' ? export.csv : export.xlsx
    validate_history_response!(integration, credential, authority, false)
    raise Pabx::Error, 'FORBIDDEN' unless report_export?

    send_data content, filename: "chamadas.#{format}", disposition: 'attachment'
  end

  def report_export?
    member = Current.account_user.reload
    %w[pabx call_center reports].none? { |name| JrcContactCenter::ModuleAccess.blocked?(member, name, 'export') } &&
      JrcContactCenter::AccessScope.new(user_context: pundit_user).policy.reports?
  end

  def date_range(integration)
    end_date = params[:end_date].present? ? Date.iso8601(params[:end_date]) : Time.zone.today
    start_date = params[:start_date].present? ? Date.iso8601(params[:start_date]) : end_date - (integration.default_period_days - 1).days
    raise ArgumentError if start_date > end_date || (end_date - start_date).to_i >= MAX_PERIOD_DAYS

    [start_date, end_date]
  end

  def apply_filters(calls)
    calls = calls.select { |call| call[:direction] == params[:direction] } if params[:direction].present?
    if params[:status] == 'missed'
      return calls.select { |call| call[:direction] == 'inbound' && call[:status] == 'unanswered' }
    end

    calls = calls.select { |call| call[:status] == params[:status] } if params[:status].present?
    calls
  end

  def with_quality_analyses(calls)
    return calls unless quality_analysis_authorized?

    call_ids = calls.filter_map { |call| JrcVoiceQuality.call_id_for(call) }
    analyses = JrcVoiceQuality::SupabaseClient.new.find_analyses_by_call_ids(account_id: Current.account.id, call_ids: call_ids)
    return calls unless quality_analysis_authorized?

    calls.map { |call| call.merge(quality_analysis: analyses[JrcVoiceQuality.call_id_for(call)]) }
  end

  def quality_analysis_authorized?
    return true unless Current.account.reload.feature_enabled?('jrc_contact_center')

    member = Current.account.account_users.find_by!(user: Current.user)
    policy = JrcContactCenter::ModulePolicy.new(pundit_user.merge(account_user: member), :contact_center)
    policy.recordings_view?
  rescue ActiveRecord::RecordNotFound
    false
  end

  def paginated_payload(calls, extension, start_date, end_date)
    page = [params.fetch(:page, 1).to_i, 1].max
    per_page = params.fetch(:per_page, 30).to_i.clamp(1, MAX_PER_PAGE)
    offset = (page - 1) * per_page
    {
      count: calls.size,
      summary: {
        total: calls.size,
        answered: calls.count { |call| call[:status] == 'answered' },
        unanswered: calls.count { |call| call[:status] == 'unanswered' }
      },
      calls: calls.slice(offset, per_page) || [],
      page: page,
      per_page: per_page,
      extension: extension,
      start_date: start_date.iso8601,
      end_date: end_date.iso8601,
      fetched_at: Time.current.iso8601
    }
  end

  def render_error(code, status)
    render json: { error: code, message: message_for(code) }, status: status
  end

  def status_for(code)
    return :gateway_timeout if code == :timeout
    return :bad_gateway if %i[unavailable provider_error invalid_response invalid_credentials].include?(code)

    :unprocessable_entity
  end

  def message_for(code)
    {
      configuration_missing: 'O histórico de chamadas ainda não foi configurado para esta conta.',
      history_disabled: 'O histórico de chamadas não está disponível para o seu usuário nesta conta.',
      invalid_period: 'O período informado é inválido.',
      invalid_credentials: 'A API do PABX rejeitou as credenciais configuradas.',
      timeout: 'A consulta ao PABX excedeu o tempo limite.',
      invalid_response: 'O PABX retornou uma resposta inválida.'
    }.fetch(code, 'Não foi possível consultar o PABX. Tente novamente.')
  end
end
