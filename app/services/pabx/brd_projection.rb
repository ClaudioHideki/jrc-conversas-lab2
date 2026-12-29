# frozen_string_literal: true

# An explicit output vocabulary. Never present a provider response or error
# message verbatim, even on flows available only to platform operators.
class Pabx::BrdProjection
  FIELDS = %w[
    id nome name alias_name descricao description tipo type ativo active web webrtc gravacao ddd status_asterisk
    strategy qtimeout qId record ringinuse paused penalty announce_position ramal pinDesc funcionalidade nota
    repeticao timeout ddr opcao redir redir_id redir_out redir_out_id via audio_id categoria_id ordem regra_id grupo_id
    dias hora_inicio hora_fim pausa_ativa pausa_inicio pausa_fim hour_ini hour_fin created_at updated_at
    label language voice saldo duracao total total_horas total_segundos totalAgent totalAgentUnique
    waitingCalls totalQueues totalCalls establishedCalls current_page per_page last_page calldate disposition
    duration billsec tempo atendidas abandonadas chamadas atendimentos quantidade media tma tme tta tte
    siteName companyName smallName retention_days call_limit versao locale context status enabled
  ].freeze
  MASK = %w[numero did number origem destino destination caller callee identify src dst].freeze
  GROUPS = %w[
    data rows items artigos membros queues filters summary ramais ramal filas audio audios uras opcoes grupo grupos cliente
    resultado dados pesquisa solicitacoes troncos agenda semana sabado domingo destino destino_out payload statusMap
    languages voices dids admins users roles permissions subusuarios aliases results regras records contatos agents
    calls legs reports report totalizadores agentes filasQuery
  ].freeze

  def initialize(mapping)
    @mapping = mapping
  end

  def call(result)
    invalid! unless result.is_a?(Hash) || result.is_a?(Array)
    invalid! if result.is_a?(Hash) && failed?(result)

    @rows = []
    @nodes = 0
    visit(result, 'root', 0)
    { rows: @rows }
  end

  private

  def invalid!
    raise Pabx::Error, 'INVALID_RESPONSE'
  end

  def failed?(value)
    value['error'].present? || value['errors'].present? || [false, 0, '0', 'error', 'failed', 'fail'].include?(value['status']) ||
      (value.key?('success') && [true, 1, '1', 'ok', 'success'].exclude?(value['success']))
  end

  def visit(value, group, depth)
    count_node!(depth)
    if value.is_a?(Array)
      value.each { |item| visit(item, group, depth + 1) }
    elsif value.is_a?(Hash)
      check_scope!(value)
      project(value, group) if group
      value.each { |key, child| descend(child, key, group, depth) }
    end
  end

  def count_node!(depth)
    @nodes += 1
    invalid! if depth > 14 || @nodes > 60_000
  end

  def descend(child, key, group, depth)
    return unless child.is_a?(Hash) || child.is_a?(Array)

    allowed = group && (GROUPS.include?(key) || key.to_s.match?(/\A\d{1,15}\z/))
    visit(child, allowed ? key : nil, depth + 1)
  end

  def check_scope!(row)
    return unless row.key?('accountcode')
    raise Pabx::Error, 'TENANT_MISMATCH' unless @mapping.matches?(row['accountcode'])
  end

  def project(row, group)
    selected = project_fields(row)
    selected['value'] = display('value', row['value']) if %w[languages voices].include?(group) && row['value'].is_a?(String)
    return if selected.empty?

    selected['grupo'] = group unless group == 'root' || group == 'data'
    @rows << selected
    invalid! if @rows.size > 25_000
  end

  def project_fields(row)
    row.slice(*FIELDS, *MASK, 'alias').filter_map do |key, value|
      next if value.nil? || value.is_a?(Hash) || value.is_a?(Array)
      next if key == 'status' && !value.to_s.match?(/\A[\w -]{1,30}\z/)

      [key, display(key, value)]
    end.to_h
  end

  def display(key, value)
    text = value.to_s
    if MASK.include?(key) || (key == 'alias' && text.match?(/\d{6,}/))
      digits = text.gsub(/\D/, '')
      return digits.size > 4 ? "•••• #{digits.last(4)}" : '••••'
    end
    text.gsub(/[[:cntrl:]]/, ' ').first(128)
  end
end
