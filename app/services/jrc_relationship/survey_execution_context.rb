class JrcRelationship::SurveyExecutionContext
  attr_reader :context, :origin

  def initialize(survey)
    @survey = survey
  end

  def blocker(ignore_activation: false)
    return 'automation_disabled' unless activation_allowed?(ignore_activation)
    return 'expired_or_responded' if expired_or_responded?
    return 'policy_changed' unless current_rule?
    return automatic_blocker if @survey.automatic_service_desk?
    return 'definition_not_available' unless definition_available?

    initialize_origin || recipient_blocker
  rescue Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound
    'source_access_denied'
  end

  def conversation(create: false)
    return automatic_conversation(create: create) if @survey.automatic_service_desk?

    origin.conversation(@survey.rule_snapshot.dig('settings', 'channel'),
                        inbox_id: @survey.rule_snapshot.dig('settings', 'delivery_inbox_id'))
  end

  def conversation_allowed?(conversation)
    return conversation && conversation.id == automatic_conversation&.id if @survey.automatic_service_desk?

    conversation && ConversationPolicy.new(context.to_h, conversation).show?
  end

  private

  def automatic_blocker
    ticket = JrcServiceDesk::Ticket.find_by(account_id: @survey.account_id, id: @survey.source_id)
    return 'source_missing' unless ticket

    @context = JrcRelationship::AutomaticServiceDeskSurvey.new(ticket, @survey.rule, nil)
    return 'source_access_denied' unless context.scope_valid? && ticket.unit_id == @survey.metadata['unit_id'] &&
                                         ticket.operator_company_id == @survey.metadata['operator_id']
    return 'recipient_changed' unless context.contact&.id == @survey.contact_id && context.company_id == @survey.company_id

    context.recipient_blocker
  end

  def automatic_conversation(create: false)
    saved = @survey.metadata['automatic_route']
    return context.conversation(saved) if saved
    return unless create

    context.routes.each do |route|
      conversation = context.conversation(route, create: true)
      next unless conversation

      @survey.update!(metadata: @survey.metadata.merge('automatic_route' => route.merge('conversation_id' => conversation.id)))
      return conversation
    end
    nil
  end

  def activation_allowed?(ignore_activation)
    ignore_activation || JrcRelationship::SurveyEngine.enabled?(@survey.account)
  end

  def expired_or_responded?
    @survey.closed_for_response?
  end

  def definition_available?
    JrcRelationship::SurveyDefinition.available_at?(@survey.definition_snapshot.fetch('settings', {}), Time.current)
  end

  def initialize_origin
    member = AccountUser.find_by(id: @survey.execution_member_id, account_id: @survey.account_id)
    return 'execution_member_missing' unless member

    @context = JrcRelationship::Context.new(member)
    return 'source_invalid' unless JrcRelationship::SurveySource::TYPES.include?(@survey.source_type)

    source = @survey.source_type.constantize.find_by(id: @survey.source_id, account_id: @survey.account_id)
    return 'source_missing' unless source

    @origin = JrcRelationship::SurveySource.new(source, context, contract_id: @survey.contract_id, product_id: @survey.product_id)
    nil
  end

  def current_rule?
    rule = @survey.rule&.reload
    rule&.active && rule.version == @survey.rule_version && rule.execution_member_id == @survey.execution_member_id &&
      rule.definition.status == 'active'
  end

  def recipient_blocker
    return 'interaction_not_completed' unless JrcRelationship::SurveyModelRuntime.source_ready?(@survey, origin)
    return 'contact_missing' unless origin.contact
    return 'recipient_changed' unless origin.contact.id == @survey.contact_id

    origin_snapshot_blocker || consent_blocker
  end

  def origin_snapshot_blocker
    return 'attendance_origin_changed' if snapshot_changed?('attendance_origin', origin.attendance_origin_signature)
    return 'commercial_origin_changed' if snapshot_changed?('commercial_origin', origin.commercial_origin_signature)
    return 'commercial_origin_changed' unless origin.contract&.id == @survey.contract_id && origin.product&.id == @survey.product_id

    nil
  end

  def snapshot_changed?(key, signature)
    @survey.metadata.key?(key) && @survey.metadata[key] != signature
  end

  def consent_blocker
    required = @survey.rule_snapshot.dig('settings', 'consent_required')
    return 'contact_or_consent_revoked' if origin.contact.blocked? || (required && origin.contact.custom_attributes['survey_consent'] != true)

    nil
  end
end
