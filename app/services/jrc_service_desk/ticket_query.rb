# frozen_string_literal: true

class JrcServiceDesk::TicketQuery
  attr_reader :context, :parameters, :relation
  CATALOGS = { 'status_id' => JrcServiceDesk::TicketStatus, 'priority_id' => JrcServiceDesk::Priority,
               'category_id' => JrcServiceDesk::Category, 'queue_id' => JrcServiceDesk::Queue }.freeze
  SORTS = { 'updated_at_desc' => { updated_at: :desc, id: :desc },
            'created_at_desc' => { created_at: :desc, id: :desc },
            'created_at_asc' => { created_at: :asc, id: :asc } }.freeze

  def initialize(user_context:, parameters: {}, scope: nil)
    @context = JrcServiceDesk::OperationalContext.new(user_context)
    Pundit.authorize(context.to_h, JrcServiceDesk::Ticket, :index?)
    @parameters = JrcServiceDesk::QueryParameters.new(parameters)
    # Intersect even when a controller provides policy_scope; callers cannot broaden it.
    authorized = Pundit.policy_scope!(context.to_h, JrcServiceDesk::Ticket)
    @relation = scope ? authorized.where(id: scope.select(:id)) : authorized
    apply_filters!
    apply_attention! if @parameters['attention']
  end

  def collection
    items = relation.order(SORTS.fetch(parameters['sort'] || 'updated_at_desc')).offset(parameters.offset).limit(parameters.per_page)
                    .preload(:account, :unit, :requester, :team, :service, :status, :priority, :category, :ticket_type, :subcategory,
                             :queue, :labels, assignee_membership: { account_user: :user })
    { items: items,
      meta: { total: relation.count, page: parameters.page, per_page: parameters.per_page } }
  end

  private

  def apply_attention!
    raise Pundit::NotAuthorizedError unless context.capability?(:dashboard_view)

    @relation = context.supervision_access.scope(relation, permission: 'dashboard_view')
    if parameters['attention'] == 'unassigned'
      @relation = relation.joins(:status).where(assignee_membership_id: nil, jrc_service_desk_ticket_statuses: { phase: %w[open waiting] })
      return
    end

    raise Pundit::NotAuthorizedError unless context.capability?(:sla_view)

    visible = context.supervision_access.scope(relation, permission: 'sla_view')
    latest_cycles = JrcServiceDesk::SlaCycle.where(account_id: context.account.id, ticket_id: visible.select(:id))
                                          .group(:ticket_id).maximum(:id).values
    clocks = JrcServiceDesk::SlaClock.where(account_id: context.account.id, sla_cycle_id: latest_cycles)
    @relation = relation.where(id: JrcServiceDesk::ClockBreachQuery.running_breaches(clocks).map(&:ticket_id).uniq)
  end

  def apply_filters!
    units = context.view_unit_scope
    if parameters['operator_company_id']
      id = parameters['operator_company_id']
      raise ActiveRecord::RecordNotFound unless units.exists?(operator_company_id: id)
      units = units.where(operator_company_id: id)
    end
    if parameters['unit_id']
      units.find(parameters['unit_id'])
      units = units.where(id: parameters['unit_id'])
    end
    @relation = relation.where(unit_id: units.select(:id))
    apply_customer_company!
    apply_customer_segment!
    if parameters['team_id']
      team = Team.where(account_id: context.account.id).find(parameters['team_id'])
      Pundit.authorize(context.to_h, team, :show?)
      @relation = relation.where(team_id: team.id)
    end
    %w[created_from created_to].each do |key|
      next unless parameters[key]

      date = Date.iso8601(parameters[key])
      date = date.next_day if key == 'created_to'
      boundary = Time.zone.local(date.year, date.month, date.day)
      @relation = relation.where("jrc_service_desk_tickets.created_at #{key == 'created_from' ? '>=' : '<'} ?", boundary)
    end
    CATALOGS.each do |key, model|
      next unless parameters[key]
      model.where(account_id: context.account.id, unit_id: units.select(:id)).find(parameters[key])
      @relation = relation.where(key => parameters[key])
    end
    if parameters['assignee_id']
      grants = JrcServiceDesk::UnitMembership.operational.where(account_id: context.account.id, unit_id: units.select(:id),
                                                      account_user_id: parameters['assignee_id'])
      raise ActiveRecord::RecordNotFound unless grants.exists?
      @relation = relation.where(assignee_membership_id: grants.select(:id))
    end
    if parameters['mine']
      @relation = relation.where(assignee_membership_id: context.active_memberships.select(:id))
    end
    @relation = relation.where(assignee_membership_id: nil) if parameters['assignment'] == 'unassigned'
    if parameters['phase']
      phases = { 'active' => %w[open waiting], 'finished' => %w[resolved closed],
                 'archived' => %w[resolved closed cancelled] }.fetch(parameters['phase'], [parameters['phase']])
      @relation = relation.joins(:status).where(jrc_service_desk_ticket_statuses: { phase: phases })
    end
    @relation = relation.where(origin_channel: parameters['source']) if parameters['source']
    return if parameters['q'].nil? || parameters['q'].empty?

    q = parameters['q']
    like = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
    match = relation.where('jrc_service_desk_tickets.title ILIKE :q OR jrc_service_desk_tickets.description ILIKE :q', q: like)
    number = JrcServiceDesk::TicketSearch.identifier(q)
    match = match.or(relation.where(id: number)) if number
    @relation = match
  end

  def apply_customer_company!
    return unless parameters['customer_company_id']
    raise Pundit::NotAuthorizedError unless context.capability?(:customers_view)

    raise Pundit::NotAuthorizedError unless JrcCustomers::DirectoryPolicy.new(context.to_h, :directory).access?

    company_id = parameters['customer_company_id']
    JrcCustomers::Company.where(account_id: context.account.id).find(company_id)
    visible = JrcServiceDesk::TicketPolicy::Scope.new(context.to_h, JrcServiceDesk::Ticket).resolve_for('customers_view')
    @relation = relation.where(id: visible.select(:id), company_id: company_id)
  end

  def apply_customer_segment!
    return unless parameters['customer_segment_id']
    raise Pundit::NotAuthorizedError unless context.capability?(:customers_view)

    customers = JrcServiceDesk::TicketPolicy::Scope.new(context.to_h, JrcServiceDesk::Ticket).resolve_for('customers_view')
    visible = relation.where(id: customers.select(:id))
    filter = JrcCustomers::ModuleSegmentFilter.new(account: context.account, actor: context.user, module_key: 'service_desk',
                                                   segment_id: parameters['customer_segment_id'])
    @relation = filter.call(visible, company_column: :company_id, contact_column: :requester_id)
  end
end
