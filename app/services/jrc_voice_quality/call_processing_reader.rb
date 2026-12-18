# frozen_string_literal: true

# The existing Processor writes these values to chamadas_pabx. This read does
# not start processing, infer an analysis, or expose provider error details.
class JrcVoiceQuality::CallProcessingReader < JrcVoiceQuality::SupabaseClient
  FIELDS = %w[account_id call_id status].freeze
  STATES = %w[processando concluido erro].freeze

  def call(account_id:, call_id:)
    raise_configuration! unless configured?

    account = scope_id!(account_id)
    id = resource_id!(call_id)
    rows = request(:get, '/chamadas_pabx', query: {
                     select: FIELDS.join(','), account_id: "eq.#{account}", call_id: "eq.#{id}", limit: 2
                   }, timeout: 5)
    unavailable! unless rows.is_a?(Array) && rows.length <= 1
    return if rows.empty?

    status_for(rows.first, account, id)
  end

  private

  def status_for(row, account, id)
    verify_analysis_row!(row, account, [id])
    state = row['status']
    unavailable! unless row.keys.sort == FIELDS.sort && (state.nil? || state.is_a?(String))

    STATES.include?(state) ? state : nil
  end

  def unavailable!
    raise JrcVoiceQuality::PersistenceError.new('Estado de processamento indisponivel.', code: :processing_state_unavailable)
  end
end
