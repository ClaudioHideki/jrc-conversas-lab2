# Keep native account, source and relationship permissions in the database.
class JrcCustomers::AuditTimeline
  def initialize(customer:, context:, company: nil, assignment: nil, relationship_timeline: nil)
    @customer = customer
    @company = company
    @assignment = assignment
    @relationship_timeline = relationship_timeline
    @account = context.fetch(:account)
    @user = context.fetch(:user)
    @member = context.fetch(:account_user)
    @query = relationship_timeline&.query || JrcCustomers::TimelineQuery.new
  end

  def call
    scope = JrcCrm::AuditEvent.where(account_id: @account.id)
    audits = scope.where(resource_type: 'Contact', resource_id: @customer.contacts.select(:id))
    audits = audits.or(scope.where(resource_type: 'Company', resource_id: @company.id)) if @company
    audits = audits.or(relationship_audits(scope)) if @assignment
    { @customer.deals => ['JrcCrm::Deal', 'Deal'], @customer.leads => ['JrcCrm::Lead', 'Lead'],
      @customer.proposals => ['JrcCrm::Proposal', 'Proposal'], @customer.contracts => ['JrcCrm::Contract'],
      @customer.orders => ['JrcCrm::SalesOrder'] }.each do |records, types|
      audits = audits.or(scope.where(resource_type: types).where(JrcCrm::AuditEvent.arel_table[:resource_id].in(@query.ids(records))))
    end
    @query.apply(audits)
  end

  private

  def relationship_audits(scope)
    context = JrcRelationship::Context.new(@member)
    boundary = scope.where(event_type: 'relationship_updated').where("metadata ->> 'assignment_id' = ?", @assignment.id.to_s)
    relationship_origins(context).map do |type, records|
      boundary.where(resource_type: type).where(JrcCrm::AuditEvent.arel_table[:resource_id].in(@query.ids(records)))
    end.reduce(&:or)
  end

  def relationship_origins(context)
    origins = { 'JrcRelationship::Assignment' => context.assignments, 'JrcCrm::Activity' => @customer.activities }
    origins.merge!(@relationship_timeline.audit_origins) if @relationship_timeline
    JrcRelationship::Workflow::MODELS.each_value do |model|
      origins[model.name] = context.records(model, timeline_query: @query)
    end
    snapshots = JrcRelationship::HealthSnapshot.where(account_id: @account.id, viewer_id: @user.id,
                                                      assignment_id: @assignment.id, access_signature: context.access_signature)
    origins['JrcRelationship::HealthSnapshot'] = JrcRelationship::SnapshotAccess.scope(context, snapshots, query: @query)
    origins
  end
end
