module JrcCrm
  class MetricsCalculatorService
    def initialize(account:, start_date:, end_date:, pipeline_id: nil, **context)
      @account = account
      @actor = context.fetch(:actor, nil)
      raise ArgumentError, 'Unknown metrics context' unless (context.keys - [:actor, :owner_id, :dashboard_scope]).empty?

      @dashboard_scope = context[:dashboard_scope]
      @pipeline_id = pipeline_id
      @owner_id = context.fetch(:owner_id, nil)
      @start_date = start_date.beginning_of_day
      @end_date = end_date.end_of_day
    end

    def call
      {
        total_leads: count_leads,
        leads_count: count_leads,
        new_leads_count: count_new_leads,
        open_deals: count_open_deals,
        open_deals_count: count_open_deals,
        pipeline_value_cents: calculate_pipeline_value,
        won_revenue_cents: calculate_won_revenue,
        weighted_value_cents: calculate_weighted_value,
        conversion_rate: calculate_conversion_rate,
        avg_ticket_cents: calculate_avg_ticket,
        average_ticket_cents: calculate_avg_ticket,
        closed_won_count: count_won_deals,
        closed_lost_count: count_lost_deals,
        overdue_activities_count: overdue_activities_count,
        stalled_deals_count: stalled_deals_count,
        funnel_stages: funnel_stages
      }
    end

    private

    def dashboard_pipeline
      return @dashboard_pipeline if defined?(@dashboard_pipeline)

      pipelines = @account.jrc_crm_pipelines.active.ordered
      @dashboard_pipeline = @pipeline_id.present? ? pipelines.find_by(id: @pipeline_id) : pipelines.first
    end

    def visible_records(key)
      return @dashboard_scope.fetch(key) if @dashboard_scope

      JrcCrm::CorporateCoverage.new(account: @account, user: @actor).restrict(@account.public_send("jrc_crm_#{key}"))
    end

    def base_deals
      if @dashboard_scope
        pipeline = dashboard_pipeline
        deals = visible_records(:deals)
        return deals.none unless pipeline

        deals = deals.where(pipeline_id: pipeline.id, stage_id: pipeline.stages.select(:id))
        deals = deals.where(owner_id: @owner_id) if @owner_id.present?
        return deals
      end

      deals = JrcCrm::CorporateCoverage.new(account: @account,
                                            user: @actor).restrict(@account.jrc_crm_deals).where(created_at: @start_date..@end_date)
      deals = deals.where(pipeline_id: @pipeline_id) if @pipeline_id.present?
      deals = deals.where(owner_id: @owner_id) if @owner_id.present?
      deals
    end

    def count_leads
      leads = visible_records(:leads).where(created_at: @start_date..@end_date)
      leads = leads.where(owner_id: @owner_id) if @owner_id.present?
      leads.count
    end

    def count_new_leads
      leads = visible_records(:leads).where(status: 'new')
      leads = leads.where(owner_id: @owner_id) if @owner_id.present?
      leads.count
    end

    def count_open_deals
      base_deals.where(status: 'open').count
    end

    def count_won_deals
      closed_deals('won').count
    end

    def count_lost_deals
      closed_deals('lost').count
    end

    def closed_deals(status)
      deals = base_deals.where(status: status)
      return deals unless @dashboard_scope

      deals.where("#{status}_at" => @start_date..@end_date)
    end

    def calculate_pipeline_value
      base_deals.where(status: 'open').sum(:value_cents)
    end

    def calculate_won_revenue
      closed_deals('won').sum(:value_cents)
    end

    def calculate_weighted_value
      if @dashboard_scope
        return base_deals.open_deals.joins(:stage).sum(
          'TRUNC(jrc_crm_deals.value_cents * COALESCE(jrc_crm_deals.probability, jrc_crm_stages.probability) / 100.0)'
        ).to_i
      end

      # Weighted value = value * probability
      # Simplified via SQL sum
      base_deals.where(status: 'open').joins(:stage).sum('jrc_crm_deals.value_cents * (jrc_crm_stages.probability / 100.0)').to_i
    end

    def calculate_conversion_rate
      total_closed = count_won_deals + count_lost_deals
      return 0 if total_closed.zero?
      
      ((count_won_deals.to_f / total_closed) * 100).round(2)
    end

    def calculate_avg_ticket
      won_count = count_won_deals
      return 0 if won_count.zero?

      (calculate_won_revenue / won_count).to_i
    end

    def overdue_activities_count
      if @dashboard_scope
        activities = visible_records(:activities).overdue
        activities = activities.where(user_id: @owner_id) if @owner_id.present?
        return activities.count
      end

      activities = JrcCrm::CorporateCoverage.new(account: @account, user: @actor)
                                            .restrict(@account.jrc_crm_activities).where(completed_at: nil).where(
                                              'due_at < ?', Time.current
                                            )
      activities = activities.where(user_id: @owner_id) if @owner_id.present?
      activities.count
    end

    def stalled_deals_count
      base_deals.where(status: 'open').where('updated_at < ?', 7.days.ago).count
    end

    def dashboard_stage_totals
      deals = base_deals.open_deals.or(closed_deals('won')).or(closed_deals('lost'))
      [deals.group(:stage_id).count, deals.group(:stage_id).sum(:value_cents)]
    end

    def funnel_stages
      pipeline = if @dashboard_scope
                   dashboard_pipeline
                 elsif @pipeline_id.present?
                   @account.jrc_crm_pipelines.find_by(id: @pipeline_id)
                 else
                   @account.jrc_crm_pipelines.active.ordered.first
                 end
      return [] unless pipeline

      if @dashboard_scope
        counts, values = dashboard_stage_totals
        stages = pipeline.stages.where(active: true).or(pipeline.stages.where(id: counts.keys))
      else
        grouped = base_deals.where(pipeline_id: pipeline.id).group(:stage_id)
        counts = grouped.count
        values = grouped.sum(:value_cents)
        stages = pipeline.stages.active
      end
      maximum = [counts.values.max.to_i, 1].max
      stages.ordered.map do |stage|
        {
          id: stage.id,
          name: stage.name,
          deals_count: counts[stage.id].to_i,
          value_cents: values[stage.id].to_i,
          percentage: ((counts[stage.id].to_f / maximum) * 100).round
        }
      end
    end
  end
end
