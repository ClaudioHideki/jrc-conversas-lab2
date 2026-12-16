# Historical scores remain readable after normal data updates. Every referenced
# native source is reauthorized before a cached score or NICO result is returned.
class JrcRelationship::SnapshotAccess
  def self.scope(context, relation, column: 'signals', require_manifest: true, query: nil)
    raise ArgumentError, 'Invalid evidence column' unless %w[signals metadata].include?(column)
    evidence = "#{relation.klass.table_name}.#{column}"
    original = relation
    relation = relation.where("#{evidence} ? '_source_ids'")
    sources(context).each do |key, native_scope|
      sql = source_ids_sql(native_scope, query)
      relation = relation.where("NOT EXISTS (SELECT 1 FROM jsonb_array_elements_text(COALESCE(#{evidence} #> '{_source_ids,#{key}}', '[]'::jsonb)) AS source_id(value) WHERE source_id.value::bigint NOT IN (#{sql}))")
    end
    relation = relation.or(original.where("NOT (#{evidence} ? '_source_ids')")) unless require_manifest
    column == 'signals' ? capability_scope(context, relation, evidence) : action_sla_scope(context, relation)
  end

  def self.source_ids_sql(native_scope, query)
    return query.ids(native_scope).to_sql if query

    native_scope.reselect(native_scope.klass.arel_table[:id]).reorder(nil).to_sql
  end
  private_class_method :source_ids_sql

  # Empty source lists do not prove continued module access. A previously
  # available factor must not survive revocation just because it counted zero.
  def self.capability_scope(context, relation, evidence)
    visibility = JrcCustomers::Visibility.new(account: context.account, user: context.user, account_user: context.member)
    available = { 'crm' => visibility.crm?, 'service_desk' => visibility.service_desk?,
                  'service_desk_sla' => visibility.service_desk_sla?, 'projects' => visibility.projects? }
    available.each do |key, allowed|
      relation = relation.where("#{evidence} #>> ARRAY['capabilities', ?] IS DISTINCT FROM 'true'", key) unless allowed
    end
    # Older snapshots may predate the explicit SLA capability bit. A captured
    # numeric SLA fact still needs its native grant, including captured zero.
    available['service_desk_sla'] ? relation : relation.where("#{evidence} ->> 'sla_breached' IS NULL")
  end
  private_class_method :capability_scope

  def self.action_sla_scope(context, relation)
    return relation unless relation.klass == JrcRelationship::Action

    visibility = JrcCustomers::Visibility.new(account: context.account, user: context.user, account_user: context.member)
    return relation if visibility.service_desk_sla?

    relation.where("jrc_relationship_actions.factors #>> '{sla,breached_count}' IS NULL")
  end
  private_class_method :action_sla_scope

  def self.sources(context)
    visibility = JrcCustomers::Visibility.new(account: context.account, user: context.user, account_user: context.member)
    contracts = visibility.crm(context.account.jrc_crm_contracts)
    orders = visibility.crm(context.account.jrc_crm_sales_orders)
    invoices = JrcCrm::Invoice.where(account_id: context.account.id, contract_id: contracts.select(:id)).or(
      JrcCrm::Invoice.where(account_id: context.account.id, sales_order_id: orders.select(:id)))
    invoices = JrcCrm::OrganizationalVisibility.new(account: context.account, user: context.user, relation: invoices).call unless context.policy.admin?
    projects = visibility.projects
    sources = {
      'conversations' => visibility.conversations, 'activities' => visibility.crm(context.account.jrc_crm_activities, owner: :user_id),
      'contracts' => contracts, 'orders' => orders, 'invoices' => invoices, 'tickets' => visibility.tickets,
      'sla_clocks' => visibility.sla_clocks,
      'projects' => projects, 'project_tasks' => visibility.project_tasks(projects),
      'csat' => CsatSurveyResponse.where(account_id: context.account.id, conversation_id: visibility.conversations.select(:id)),
      'messages' => Message.where(account_id: context.account.id, conversation_id: visibility.conversations.select(:id), private: false),
      'ticket_events' => visibility.ticket_events(visibility.tickets),
      'project_events' => JrcProjects::AuditEvent.where(account_id: context.account.id, auditable_type: 'JrcProjects::Project', auditable_id: projects.select(:id)).or(
        JrcProjects::AuditEvent.where(account_id: context.account.id, auditable_type: 'JrcProjects::Task', auditable_id: visibility.project_tasks(projects).select(:id))),
      'surveys' => context.records(JrcRelationship::Survey),
      'plans' => context.records(JrcRelationship::SuccessPlan)
    }
    sources['calls'] = visibility.calls(contact_ids: context.account.contacts.select(:id), conversation_ids: visibility.conversations.select(:id)) if defined?(::Call)
    sources
  end
end
