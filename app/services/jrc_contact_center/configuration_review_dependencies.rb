# Local configuration references only, never a claim of impact on the PBX.
class JrcContactCenter::ConfigurationReviewDependencies
  def initialize(source:, unit:, context:)
    @source = source
    @unit = unit
    @context = context
    @account = context.fetch(:account)
  end

  def call
    records = configured_references
    token = JrcContactCenter::ConfigurationRevision.content_token(
      [JrcContactCenter::ConfigurationRevision.token(@unit), records, actor_state]
    )
    { 'revision' => token, 'impact' => impact(records) }
  end

  private

  def queues
    relation = JrcContactCenter::AccessScope.new(user_context: @context).queues.where(unit_id: @unit.id)
    @source.is_a?(JrcContactCenter::Queue) ? relation.where(id: @source.id) : relation
  end

  def configured_references
    relation = queues
    links = JrcContactCenter::TeamQueueLink.where(account: @account, queue_id: relation.select(:id)).order(:id).map(&:attributes)
    {
      'queues' => relation.order(:id).map(&:attributes),
      'memberships' => JrcContactCenter::QueueMembership.where(account: @account, queue_id: relation.select(:id)).order(:id).map(&:attributes),
      'team_links' => links,
      'team_states' => JrcContactCenter::TeamState.where(account: @account, team_id: links.pluck('team_id')).order(:id).map(&:attributes),
      'local_ivrs_in_unit' => current_ivr_versions
    }
  end

  def impact(records)
    { 'queues' => records.fetch('queues').length, 'configured_memberships' => records.fetch('memberships').length,
      'team_queue_links' => records.fetch('team_links').length, 'local_ivrs_in_unit' => records.fetch('local_ivrs_in_unit').length,
      'provider_state' => 'not_verified', 'provider_applied' => false }
  end

  def current_ivr_versions
    context = JrcContactCenter::IvrDraftAccess.new(context: @context)
    drafts = context.relation.where(unit_id: @unit.id)
    JrcContactCenter::IvrDraftVersion.where(account: @account, ivr_draft_id: drafts.select(:id))
                                     .select('DISTINCT ON (ivr_draft_id) id, ivr_draft_id, revision')
                                     .order(:ivr_draft_id, revision: :desc).map { |row| row.attributes.slice('id', 'ivr_draft_id', 'revision') }
  end

  def actor_state
    member = @context.fetch(:account_user)
    [member.id, member.user_id, member.role, member.custom_role_id, member.permissions.sort,
     member.custom_role&.permissions&.sort]
  end
end
