# frozen_string_literal: true

# Existing unit storage and native authority; local intent never applies provider changes.
class Api::V1::Accounts::JrcContactCenter::UnitRecordingPolicyDraftsController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :private_response
  rescue_from ArgumentError, ActionController::ParameterMissing, JSON::ParserError, with: :invalid_request

  def show
    authorize_contact_center!(:configure?)
    unit = contact_center_access.units.find(policy_unit_id)
    render json: presentation(unit)
  end

  def update
    authorize_contact_center!(:configure?)
    input = policy_document
    unit = configuration_write.update!(contact_center_access.units, policy_unit_id, expected_revision: input['expected_revision']) do
      current = contact_center_access.units.find(policy_unit_id)
      definition = reviewed_definition(current, input)
      { settings: current.settings.merge(JrcContactCenter::RecordingPolicyDraft::KEY => definition) }
    end
    render json: presentation(unit)
  end

  def review
    input = policy_document(review: true)
    JrcContactCenter::AuthorityTransaction.call(account: Current.account, member: pundit_user.fetch(:account_user)) do
      unit, scope = reviewed_scope(input)
      selection = input['preview_queue_id'].present? ? scope.selection(input['preview_queue_id']) : nil
      render json: base_presentation(unit, scope.reviewed_definition).merge(
        expected_context: scope.review_token, summary: scope.summary, persisted: false, selection: selection
      )
    end
  end

  def criteria
    authorize_contact_center!(:configure?)
    unit = contact_center_access.units.find(policy_unit_id)
    teams = criteria_teams(unit)
    page = params.fetch(:page, '1')
    raise ArgumentError unless page.is_a?(String) && page.match?(/\A[1-9][0-9]{0,5}\z/)

    render json: criteria_presentation(unit, teams, page.to_i)
  end

  private

  def reviewed_scope(input)
    access = JrcContactCenter::AccessScope.new(user_context: pundit_user)
    raise Pundit::NotAuthorizedError unless access.policy.configure?

    unit = access.units.find(policy_unit_id)
    JrcContactCenter::ConfigurationRevision.check!(unit, input['expected_revision'])
    definition = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.fetch('recording_policy_draft'))
    raise ArgumentError unless definition['schema_version'] == 3

    scope = policy_scope(unit, definition)
    scope.validate!
    [unit, scope]
  end

  def criteria_presentation(unit, teams, page)
    total = teams.count
    rows = teams.offset((page - 1) * 20).limit(20).map { |team| team_choice(unit, team) }
    base_payload.merge(unit_id: unit.id.to_s, category: 'team_ids', items: rows,
                       meta: { total: total, page: page, per_page: 20, pages: (total.to_f / 20).ceil })
  end

  def criteria_query
    query = params.fetch(:q, '')
    raise ArgumentError unless query.is_a?(String) && query.valid_encoding? && query.length <= 100 && query.exclude?("\0")

    query
  end

  def criteria_teams(unit)
    raise ArgumentError unless params.fetch(:category, 'team_ids') == 'team_ids'

    query = criteria_query
    ids = JrcContactCenter::TeamQueueLink.where(account: Current.account,
                                                queue_id: contact_center_access.queues.where(unit_id: unit.id).select(:id)).select(:team_id)
    teams = Current.account.teams.where(id: ids).order(:name, :id)
    query.present? ? teams.where('teams.name ILIKE ?', "%#{ActiveRecord::Base.sanitize_sql_like(query)}%") : teams
  end

  def team_choice(unit, team)
    links = JrcContactCenter::TeamQueueLink.where(account: Current.account, team: team).select(:queue_id)
    now = Time.current
    queue = contact_center_access.queues.where(unit_id: unit.id, id: links, status: 'active')
                                 .where('active_from IS NULL OR active_from <= ?', now)
                                 .where('active_until IS NULL OR active_until > ?', now).includes(:unit).first
    reason = queue ? JrcContactCenter::TeamQueueScope.new(account: Current.account, team: team).reason(queue) : 'no_active_queue_link'
    { id: team.id.to_s, name: team.name, unit_id: unit.id.to_s, eligible: reason.nil?, reason: reason }
  end

  def policy_scope(unit, definition)
    JrcContactCenter::RecordingPolicySetScope.new(unit: unit, context: pundit_user, definition: definition)
  end

  def reviewed_definition(unit, input)
    definition = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.fetch('recording_policy_draft'))
    if definition['schema_version'] == 3
      scope = policy_scope(unit, definition)
      scope.validate!
      JrcContactCenter::ConfigurationRevision.check_token!(scope.review_token, input['expected_context'])
      return scope.reviewed_definition
    end
    if JrcContactCenter::RecordingPolicyDraft.stored(unit)&.fetch('schema_version') == 3
      raise JrcContactCenter::OperationError.new('recording_policy_downgrade_blocked', status: :conflict)
    end

    JrcContactCenter::RecordingPolicyDraft.require_current_confirmation!(definition)
    JrcContactCenter::RecordingPolicyDraft.authorize_queues!(unit: unit, definition: definition, scope: contact_center_access.queues)
    definition
  end

  def policy_unit_id
    JrcServiceDesk::Input.id(params[:id])
  end

  def presentation(unit)
    definition = JrcContactCenter::RecordingPolicyDraft.stored(unit)
    if definition && definition['schema_version'] == 3
      scope = policy_scope(unit, definition)
      scope.authorize!
      state = definition.fetch('criteria_revision') == scope.reference_revision ? 'current' : 'review_required'
      return base_presentation(unit, definition).merge(criteria_state: state, summary: scope.summary)
    end
    JrcContactCenter::RecordingPolicyDraft.authorize_queues!(unit: unit, definition: definition, scope: contact_center_access.queues) if definition
    base_presentation(unit, definition)
  end

  def base_presentation(unit, definition)
    base_payload.merge(unit_id: unit.id.to_s, unit_name: unit.name, time_zone: unit.timezone,
                       revision: JrcContactCenter::ConfigurationRevision.token(unit), draft: definition,
                       applied: false, provider_state: 'not_verified')
  end

  def policy_document(review: false)
    raise ArgumentError unless request.media_type == 'application/json' && request.raw_post.bytesize.between?(1, 16_384)

    values = ActiveSupport::JSON.decode(request.raw_post)
    fields = review ? %w[recording_policy_draft expected_revision preview_queue_id] : %w[recording_policy_draft expected_revision expected_context]
    raise ArgumentError unless valid_document_fields?(values, fields)

    draft = values['recording_policy_draft']
    raise ArgumentError unless valid_context_field?(values, draft)

    values
  end

  def valid_document_fields?(values, fields)
    values.is_a?(Hash) && (values.keys - fields).empty? && values.key?('recording_policy_draft')
  end

  def valid_context_field?(values, draft)
    !values.key?('expected_context') || (draft.is_a?(Hash) && draft['schema_version'] == 3)
  end

  def private_response
    response.headers['Cache-Control'] = 'private, no-store'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end

  def invalid_request
    render json: base_payload.merge(error: JrcContactCenter::RecordingPolicyDraft::ERROR), status: :unprocessable_entity
  end
end
