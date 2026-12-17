# Only audited shared-engine enrollment and persisted provider timestamps are
# delivery evidence. Public links and legacy rows are disclosed separately.
class JrcRelationship::SurveyDeliveryMetrics
  def initialize(context, scope, available: true, period: {})
    @context = context
    @scope = scope
    @available = available
    @period = period
  end

  def call
    return { available: false, reason: 'response_period_requires_cohort', period: @period } unless @available

    total, answered, awaiting, available, queued, failed, sent, delivered, confirmed, legacy, untracked = counts
    { available: true, source: 'authorized_survey_enrollment_and_native_delivery', period: @period }
      .merge(eligible_count: total, eligible_answered_count: answered, awaiting_count: awaiting,
             available_link_count: available, queued_count: queued, failed_count: failed,
             response_rate: total.positive? ? 100.0 * answered / total : nil,
             response_numerator: answered, response_denominator: total,
             sent_count: sent, delivered_count: delivered,
             delivery_rate: sent.positive? ? 100.0 * confirmed / sent : nil,
             delivery_numerator: confirmed, delivery_denominator: sent,
             legacy_count: legacy, untracked_count: untracked)
  end

  private

  def counts
    surveys = JrcRelationship::Survey.arel_table
    decisions = JrcRelationship::SurveyDispatchDecision.where(account: @context.account, state: 'scheduled', reason: 'eligible')
                                                       .where.not(survey_id: nil).select(:survey_id)
    # Classify the scoped rows once; repeated decisions cannot multiply counts.
    rows = @scope.reorder(nil).reselect(
      *%i[id source_type status responded_at link_revoked_at expires_at sent_at delivered_at].map { |column| surveys[column] },
      Arel::Nodes::As.new(surveys[:id].in(decisions.arel), Arel.sql('eligible'))
    ).distinct

    JrcRelationship::Survey.unscoped.from(rows, :delivery_rows).pick(
      Arel.sql('COUNT(*) FILTER (WHERE eligible)'),
      Arel.sql('COUNT(*) FILTER (WHERE eligible AND responded_at IS NOT NULL)'),
      Arel.sql(<<~SQL.squish, Time.current),
        COUNT(*) FILTER (WHERE eligible AND responded_at IS NULL AND link_revoked_at IS NULL
          AND status IN ('sent', 'delivered', 'available') AND (expires_at IS NULL OR expires_at > ?))
      SQL
      Arel.sql("COUNT(*) FILTER (WHERE eligible AND status = 'available')"),
      Arel.sql("COUNT(*) FILTER (WHERE eligible AND status IN ('queued', 'dispatching'))"),
      Arel.sql("COUNT(*) FILTER (WHERE eligible AND status IN ('failed', 'blocked', 'unknown'))"),
      Arel.sql('COUNT(*) FILTER (WHERE eligible AND sent_at IS NOT NULL)'),
      Arel.sql('COUNT(*) FILTER (WHERE eligible AND delivered_at IS NOT NULL)'),
      Arel.sql('COUNT(*) FILTER (WHERE eligible AND sent_at IS NOT NULL AND delivered_at IS NOT NULL)'),
      Arel.sql('COUNT(*) FILTER (WHERE source_type IS NULL)'),
      Arel.sql('COUNT(*) FILTER (WHERE NOT eligible AND source_type IS NOT NULL)')
    )
  end
end
