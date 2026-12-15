# frozen_string_literal: true

# Current authorized native references. Provider catalogs remain unavailable, never inferred from local drafts.
class JrcContactCenter::RecordingPolicySetScope
  def initialize(unit:, context:, definition:)
    @unit = unit
    @context = context
    @account = context.fetch(:account)
    @definition = definition
    valid = unit.account_id == @account.id && definition['scope_snapshot'] == JrcContactCenter::RecordingPolicyDraft.scope_snapshot(unit)
    raise ActiveRecord::RecordNotFound unless valid

    @access = JrcContactCenter::AccessScope.new(user_context: context)
    raise Pundit::NotAuthorizedError unless @access.policy.configure?

    @access.units.find(unit.id)
  end

  def authorize!
    base_queues.find(selected_ids('queue_ids'))
    found = teams.pluck(:id).sort
    linked = links.pluck(:team_id).uniq.sort
    raise ActiveRecord::RecordNotFound unless found == selected_ids('team_ids') && linked == found

    companies
    provider = @definition.fetch('policies').any? { |row| JrcContactCenter::RecordingPolicyCriteria.provider_criteria?(row.fetch('criteria')) }
    raise JrcContactCenter::OperationError, 'recording_policy_catalog_unavailable' if provider

    true
  end

  def validate!
    authorize!
    validate_active_teams!
    JrcContactCenter::RecordingPolicySelection.new(unit: @unit, definition: @definition).validate_priorities!(validation_contexts)
  end

  def reference_revision
    @reference_revision ||= begin
      values = [JrcContactCenter::RecordingPolicyDraft.scope_snapshot(@unit), @unit.slice('status', 'timezone'),
                queues.map(&:attributes), teams.map(&:attributes), links.map(&:attributes), team_states, team_scopes, contexts]
      values << companies.map { |company| company.slice('id', 'account_id', 'relationship_type', 'active', 'updated_at') } if company_schema?
      JrcContactCenter::ConfigurationRevision.content_token(values)
    end
  end

  def review_token
    member = @context.fetch(:account_user)
    actor = [member.id, member.user_id, member.role, member.custom_role_id, member.permissions.sort,
             member.custom_role&.permissions&.sort]
    JrcContactCenter::ConfigurationRevision.content_token(
      [JrcContactCenter::ConfigurationRevision.token(@unit), @definition.except('criteria_revision'), reference_revision, actor]
    )
  end

  def reviewed_definition
    @definition.merge('criteria_revision' => reference_revision)
  end

  def selection(queue_id, company_id: nil)
    authorize!
    value = preview_queue_context(queue_id)
    if company_id.present?
      raise ArgumentError unless company_schema?

      value = value.merge('company_ids' => [company_catalog.find(company_id).id.to_s])
    end
    JrcContactCenter::RecordingPolicySelection.new(unit: @unit, definition: @definition).call(value)
  end

  def summary
    { 'configured_policies' => @definition.fetch('policies').length,
      'active_local_policies' => @definition.fetch('policies').count { |row| row.fetch('active') },
      'priority_order' => 'lower_first', 'priority_ties' => 'blocked', 'between_categories' => 'AND',
      'within_category' => 'OR', 'unit_id' => @unit.id.to_s,
      'available_categories' => available_categories, 'unavailable_categories' => %w[ivr_ids extension_ids call_types],
      'provider_state' => 'not_verified', 'applied' => false }
  end

  private

  def company_schema?
    @definition.fetch('schema_version') == 4
  end

  def company_catalog
    @company_catalog ||= JrcContactCenter::RecordingPolicyCompanies.new(context: @context)
  end

  def companies
    @companies ||= company_schema? ? company_catalog.records(selected_ids('company_ids')) : []
  end

  def available_categories
    values = %w[queue_ids team_ids]
    values << 'company_ids' if company_schema? && JrcContactCenter::RecordingPolicyCompanies.available?(@context)
    values
  end

  def preview_queue_context(id)
    return empty_context if id.blank?

    queue = base_queues.includes(:unit).find(JrcServiceDesk::Input.id(id))
    context_for(queue)
  end

  def validation_contexts
    return contexts unless company_schema?

    contexts.lazy.flat_map do |value|
      [nil, *selected_ids('company_ids')].map { |id| value.merge('company_ids' => id ? [id.to_s] : []) }
    end
  end

  def base_queues
    @access.queues.where(account_id: @account.id, unit_id: @unit.id)
  end

  def selected_ids(category)
    @definition.fetch('policies').flat_map { |row| row.fetch('criteria').fetch(category) }.map(&:to_i).uniq.sort
  end

  def teams
    @teams ||= @account.teams.where(id: selected_ids('team_ids')).order(:id).to_a
  end

  def links
    @links ||= JrcContactCenter::TeamQueueLink.where(account: @account, team_id: selected_ids('team_ids'),
                                                     queue_id: base_queues.select(:id)).order(:id).to_a
  end

  def queues
    ids = (selected_ids('queue_ids') + links.map(&:queue_id)).uniq.sort
    @queues ||= base_queues.where(id: ids).includes(:unit).order(:id).to_a
  end

  def team_states
    JrcContactCenter::TeamState.where(account: @account, team_id: selected_ids('team_ids')).order(:id).map(&:attributes)
  end

  def team_scopes
    JrcCrm::TeamScope.where(account: @account, team_id: selected_ids('team_ids')).order(:id).map(&:attributes)
  end

  def contexts
    @contexts ||= [empty_context, *queues.map { |queue| context_for(queue) }]
  end

  def empty_context
    JrcContactCenter::RecordingPolicyCriteria.categories(@definition.fetch('schema_version')).index_with { [] }.merge('unit_id' => @unit.id.to_s)
  end

  def context_for(queue)
    available = team_queue_eligibility.select { |_team_id, ids| ids.include?(queue.id) }.keys
    empty_context.merge('queue_ids' => [queue.id.to_s], 'team_ids' => available.map(&:to_s))
  end

  def team_queue_eligibility
    @team_queue_eligibility ||= teams.to_h do |team|
      ids = links.select { |row| row.team_id == team.id }.map(&:queue_id)
      allowed = JrcContactCenter::TeamQueueScope.new(account: @account, team: team)
                                                .eligible_queue_ids(base_queues.where(id: ids), unit: @unit)
      [team.id, allowed]
    end
  end

  def validate_active_teams!
    needed = @definition.fetch('policies').select { |row| row.fetch('active') }.flat_map { |row| row.fetch('criteria').fetch('team_ids') }.uniq
    available = contexts.flat_map { |row| row.fetch('team_ids') }.uniq
    return if (needed - available).empty?

    raise JrcContactCenter::OperationError, 'recording_policy_team_unavailable'
  end
end
