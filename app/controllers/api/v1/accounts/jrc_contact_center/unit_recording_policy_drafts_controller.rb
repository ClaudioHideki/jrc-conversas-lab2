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
      selection = policy_selection(scope, input)
      render json: base_presentation(unit, scope.reviewed_definition).merge(
        expected_context: scope.review_token, summary: scope.summary, persisted: false, selection: selection
      )
    end
  end

  def criteria
    authorize_contact_center!(:configure?)
    unit = contact_center_access.units.find(policy_unit_id)
    payload = JrcContactCenter::RecordingPolicyCatalog.new(unit: unit, context: pundit_user).call(
      category: params.fetch(:category, 'team_ids'), query: params.fetch(:q, ''), page: params.fetch(:page, '1')
    )
    render json: base_payload.merge(payload)
  end

  private

  def reviewed_scope(input)
    access = JrcContactCenter::AccessScope.new(user_context: pundit_user)
    raise Pundit::NotAuthorizedError unless access.policy.configure?

    unit = access.units.find(policy_unit_id)
    JrcContactCenter::ConfigurationRevision.check!(unit, input['expected_revision'])
    definition = build_authorized_definition(unit, input)
    raise ArgumentError unless JrcContactCenter::RecordingPolicySetDefinition.supported_version?(definition['schema_version'])

    scope = policy_scope(unit, definition)
    scope.validate!
    [unit, scope]
  end

  def policy_selection(scope, input)
    return unless input['preview_queue_id'].present? || input['preview_company_id'].present?

    scope.selection(input['preview_queue_id'], company_id: input['preview_company_id'])
  end

  def authorize_stored_policy!(unit)
    stored = JrcContactCenter::RecordingPolicyDraft.stored(unit)
    return unless stored

    if JrcContactCenter::RecordingPolicySetDefinition.supported_version?(stored['schema_version'])
      policy_scope(unit, stored).authorize!
    else
      JrcContactCenter::RecordingPolicyDraft.authorize_queues!(unit: unit, definition: stored, scope: contact_center_access.queues)
    end
  end

  def policy_scope(unit, definition)
    JrcContactCenter::RecordingPolicySetScope.new(unit: unit, context: pundit_user, definition: definition)
  end

  def reviewed_definition(unit, input)
    definition = build_authorized_definition(unit, input)
    if JrcContactCenter::RecordingPolicySetDefinition.supported_version?(definition['schema_version'])
      scope = policy_scope(unit, definition)
      scope.validate!
      JrcContactCenter::ConfigurationRevision.check_token!(scope.review_token, input['expected_context'])
      return scope.reviewed_definition
    end
    JrcContactCenter::RecordingPolicyDraft.require_current_confirmation!(definition)
    JrcContactCenter::RecordingPolicyDraft.authorize_queues!(unit: unit, definition: definition, scope: contact_center_access.queues)
    definition
  end

  def build_authorized_definition(unit, input)
    authorize_stored_policy!(unit)
    definition = JrcContactCenter::RecordingPolicyDraft.build(unit: unit, values: input.fetch('recording_policy_draft'))
    existing = JrcContactCenter::RecordingPolicyDraft.stored(unit)
    previous = existing&.fetch('schema_version')
    if JrcContactCenter::RecordingPolicySetDefinition.supported_version?(previous) && definition.fetch('schema_version') < previous
      raise JrcContactCenter::OperationError.new('recording_policy_downgrade_blocked', status: :conflict)
    end

    definition
  end

  def policy_unit_id
    JrcServiceDesk::Input.id(params[:id])
  end

  def presentation(unit)
    definition = JrcContactCenter::RecordingPolicyDraft.stored(unit)
    if definition && JrcContactCenter::RecordingPolicySetDefinition.supported_version?(definition['schema_version'])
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
                       applied: false, provider_state: 'not_verified',
                       criteria_capabilities: { company_ids: JrcContactCenter::RecordingPolicyCompanies.available?(pundit_user) })
  end

  def policy_document(review: false)
    raise ArgumentError unless request.media_type == 'application/json' && request.raw_post.bytesize.between?(1, 16_384)

    values = ActiveSupport::JSON.decode(request.raw_post)
    fields = review ? %w[recording_policy_draft expected_revision preview_queue_id
                         preview_company_id] : %w[recording_policy_draft expected_revision expected_context]
    raise ArgumentError unless valid_document_fields?(values, fields)

    draft = values['recording_policy_draft']
    raise ArgumentError unless valid_context_field?(values, draft)

    values
  end

  def valid_document_fields?(values, fields)
    values.is_a?(Hash) && (values.keys - fields).empty? && values.key?('recording_policy_draft')
  end

  def valid_context_field?(values, draft)
    return true unless values.key?('expected_context')

    draft.is_a?(Hash) && JrcContactCenter::RecordingPolicySetDefinition.supported_version?(draft['schema_version'])
  end

  def private_response
    response.headers['Cache-Control'] = 'private, no-store'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end

  def invalid_request
    render json: base_payload.merge(error: JrcContactCenter::RecordingPolicyDraft::ERROR), status: :unprocessable_entity
  end
end
