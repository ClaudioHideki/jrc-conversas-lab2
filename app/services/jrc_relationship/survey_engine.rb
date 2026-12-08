require 'digest'

class JrcRelationship::SurveyEngine
  def self.evaluate_closure(source:, cycle_key:, contract_id: nil, product_id: nil)
    references = { contract_id: contract_id, product_id: product_id }
    return if source.is_a?(JrcServiceDesk::Ticket) && JrcRelationship::AutomaticServiceDeskSurvey.rule_for(source)
    return new(source: source, cycle_key: cycle_key, **references).call unless enabled?(source.account)

    chosen = closure_rule(source, cycle_key, references)
    # Execution identity is explicitly configured on the chosen policy, never an account administrator inferred by the job.
    new(source: source, cycle_key: cycle_key, member: chosen&.execution_member, **references).call
  end

  def self.closure_rule(source, cycle_key, references)
    rules = JrcRelationship::SurveyRule.where(account_id: source.account_id).includes(:execution_member, :definition)
    candidates = rules.filter_map do |rule|
      next unless closure_candidate?(rule, source)

      new(source: source, cycle_key: cycle_key, member: rule.execution_member, **references).preview[:rule]
    end
    candidates.max_by { |rule| [rule.specificity, rule.priority, rule.version, rule.id] }
  end

  def self.closure_candidate?(rule, source)
    return false if source.is_a?(JrcContactCenter::CallSession) && rule.matchers['source_type'] != source.class.name

    rule.execution_member && (rule.matchers['source_type'].blank? || rule.matchers['source_type'] == source.class.name)
  end
  private_class_method :closure_rule, :closure_candidate?

  def self.evaluate_event(source:, cycle_key:, event:, rule_id: nil)
    raise ArgumentError, 'Unsupported survey event' unless %w[closure first_agent_response manual].include?(event)
    return if event == 'closure' && source.is_a?(JrcServiceDesk::Ticket) && JrcRelationship::AutomaticServiceDeskSurvey.rule_for(source)

    rules = JrcRelationship::SurveyRule.where(account_id: source.account_id).includes(:execution_member, :definition)
    rules = rules.where(id: rule_id) if rule_id
    candidate = rules.filter_map do |rule|
      next unless closure_candidate?(rule, source) && JrcRelationship::SurveyModelRuntime.matches?(rule, source, event)
      preview = new(source: source, cycle_key: cycle_key, member: rule.execution_member, event: event, rule_id: rule_id).preview
      preview[:rule]
    end.max_by { |rule| [rule.specificity, rule.priority, rule.version, rule.id] }
    new(source: source, cycle_key: cycle_key, member: candidate&.execution_member, event: event, rule_id: rule_id).call
  end

  def self.evaluate_service_desk_closure(event)
    source = JrcServiceDesk::Ticket.find_by(account_id: event.account_id, unit_id: event.unit_id, id: event.ticket_id)
    return unless source && enabled?(source.account)

    source.account.with_lock do
      rule = JrcRelationship::AutomaticServiceDeskSurvey.rule_for(source)
      next unless rule&.active? && rule.definition.status == 'active'

      execution = JrcRelationship::AutomaticServiceDeskSurvey.new(source, rule, event)
      next unless execution.event_valid? && execution.scope_valid?

      new(source: source, cycle_key: execution.cycle_key).enroll_service_desk_closure(execution)
    end
  end

  def self.enabled?(account)
    account.active? && account.feature_enabled?('jrc_relationship') &&
      JrcRelationship::Configuration.find_by(account_id: account.id, scope_key: 'account')&.effective_rules&.fetch('survey_automation_enabled',
                                                                                                                   false) == true
  end

  def self.native_csat_response(response)
    survey = JrcRelationship::Survey.where(account_id: response.account_id, kind: 'csat')
                                    .where("metadata ->> 'sent_message_id' = ?", response.message_id.to_s).first
    return unless survey

    JrcRelationship::SurveyResponse.new(survey).call(answers: { survey.questions.first.fetch('key') => response.rating },
                                                     comment: response.feedback_message, native_response_id: response.id)
  end

  def initialize(source:, cycle_key:, member: nil, contract_id: nil, product_id: nil, event: 'closure', rule_id: nil)
    @source = source
    @event = event
    @requested_rule_id = rule_id
    @cycle_key = cycle_key.to_s
    @member = member
    @commercial_ids = { contract_id: contract_id, product_id: product_id }
    raise ArgumentError, 'Invalid closure cycle' unless @cycle_key.length.between?(1, 180)
    raise ArgumentError, 'Unsupported survey source' unless source.persisted? && JrcRelationship::SurveySource::TYPES.include?(source.class.name)

    @account = source.account
  end

  def call
    @account.with_lock do
      # Rule selection, its version, frequency and dedupe key belong to the same tenant transaction.
      result = preview
      key = evaluation_key(result)
      decision = JrcRelationship::SurveyDispatchDecision.find_or_initialize_by(account_id: @account.id, evaluation_key: key)
      next decision if decision.persisted?

      persist_decision!(decision, frequency_result(result))
    end
  end

  def enroll_service_desk_closure(execution)
    key = Digest::SHA256.hexdigest(["automatic-service-desk", @source.id, @cycle_key].join(':'))
    decisions = JrcRelationship::SurveyDispatchDecision.where(account: @account, source_type: @source.class.name,
      source_id: @source.id, cycle_key: @cycle_key)
    prior = decisions.find_by(evaluation_key: key) || decisions.where.not(survey_id: nil).first
    return prior if prior

    rule = execution.rule
    reason = execution.recipient_blocker
    reason ||= 'definition_not_available' unless rule.definition.available_at?(execution.event.created_at)
    survey = build_automatic_survey!(execution) unless reason
    decision = decisions.create!(evaluation_key: key, rule: rule, rule_version: rule.version, evaluated_at: Time.current,
      closure_event_id: execution.event.id,
      survey: survey, state: reason ? 'skipped' : 'scheduled', reason: reason || 'eligible')
    execution.audit!(survey, after: { event_id: execution.event.id, cycle_key: @cycle_key }, action: 'survey_auto_enrolled') if survey
    decision
  end

  def preview(ignore_activation: false)
    return { state: 'skipped', reason: 'automation_disabled' } unless ignore_activation || self.class.enabled?(@account)

    membership = execution_membership
    return { state: 'blocked', reason: 'execution_member_missing' } unless membership

    context = JrcRelationship::Context.new(membership)
    origin = JrcRelationship::SurveySource.new(@source, context, **@commercial_ids)
    rule = matching_rule(origin)
    return { state: 'skipped', reason: 'rule_missing' } unless rule

    eligibility_result(origin, rule, membership)
  rescue Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound
    { state: 'blocked', reason: 'source_access_denied' }
  end

  private

  def build_automatic_survey!(execution)
    rule = execution.rule
    recorded = execution.event.data.fetch('survey_origin')
    agent_id = recorded['agent_id']
    agent_id = nil if agent_id && !@account.users.exists?(agent_id)
    metadata = { 'question' => rule.definition.questions.first.fetch('text'), 'unit_id' => @source.unit_id,
                 'operator_id' => @source.operator_company_id, 'closure_event_id' => execution.event.id,
                 'survey_trigger' => 'closure' }
    JrcRelationship::Survey.create!(policy_attributes(rule).merge(account: @account, contact: execution.contact,
      company_id: execution.company_id, agent_id: agent_id, team_id: recorded['team_id'],
      source_type: @source.class.name, source_id: @source.id, cycle_key: @cycle_key, metadata: metadata,
      automatic_service_desk: true, token_digest: Digest::SHA256.hexdigest(SecureRandom.hex(32)),
      status: 'scheduled', scheduled_at: Time.current))
  end

  def execution_membership
    AccountUser.find_by(id: @member.id, account_id: @account.id, user_id: @member.user_id) if @member
  end

  def eligibility_result(origin, rule, membership)
    state, reason = origin_eligibility(origin, rule) || rule_eligibility(rule, membership) || contact_eligibility(origin, rule) || channel_eligibility(origin, rule) || %w[scheduled eligible]
    { rule: rule, source: origin, state: state, reason: reason }
  end

  def matching_rule(origin)
    attributes = origin.attributes
    rows = JrcRelationship::SurveyRule.where(account_id: @account.id).includes(:definition).to_a
    rows.select { |row| (!@requested_rule_id || row.id.to_s == @requested_rule_id.to_s) && JrcRelationship::SurveyModelRuntime.matches?(row, @source, @event) && explicit_contact_center_rule?(row) && row.matchers.all? { |key, value| value.to_s == attributes[key].to_s } }
        .max_by { |row| [row.specificity, row.priority, row.version, row.id] }
  end

  def explicit_contact_center_rule?(rule)
    !@source.is_a?(JrcContactCenter::CallSession) || rule.matchers['source_type'] == @source.class.name
  end

  def origin_eligibility(origin, rule)
    early = JrcRelationship::SurveyModelRuntime.configuration(rule) && %w[first_agent_response manual].include?(@event)
    return %w[skipped interaction_not_completed] unless early || origin.completed?
    return %w[blocked contact_missing] unless origin.contact

    nil
  end

  def rule_eligibility(rule, membership)
    return %w[skipped rule_disabled] unless rule.active && rule.definition.status == 'active'
    return %w[blocked execution_member_mismatch] unless rule.execution_member_id == membership.id
    return %w[skipped definition_not_available] unless rule.definition.available_at?(JrcRelationship::SurveyModelRuntime.scheduled_at(rule))

    nil
  end

  def channel_eligibility(origin, rule)
    return unless JrcRelationship::SurveyModelRuntime.configuration(rule)
    %w[blocked channel_unavailable] unless JrcRelationship::SurveyModelRuntime.channel(rule, origin)
  end

  def contact_eligibility(origin, rule)
    return %w[skipped contact_blocked] if origin.contact.blocked?
    return %w[skipped consent_missing] if rule.effective_settings['consent_required'] && origin.contact.custom_attributes['survey_consent'] != true

    nil
  end

  def evaluation_key(result)
    policy_key = result[:rule] ? "#{result[:rule].id}:#{result[:rule].version}" : result[:reason]
    Digest::SHA256.hexdigest([@source.class.name, @source.id, @cycle_key, policy_key].join(':'))
  end

  def frequency_result(result)
    return result unless result[:state] == 'scheduled' && frequency_exceeded?(result[:rule], result[:source])

    result.merge(state: 'skipped', reason: 'frequency_exceeded')
  end

  def persist_decision!(decision, result)
    survey = build_survey!(result[:rule], result[:source]) if result[:state] == 'scheduled'
    decision.update!(source_type: @source.class.name, source_id: @source.id, cycle_key: @cycle_key,
                     state: result[:state], reason: result[:reason], rule: result[:rule], rule_version: result[:rule]&.version,
                     survey: survey, evaluated_at: Time.current)
    decision
  end

  def frequency_exceeded?(rule, origin)
    days = rule.effective_settings['frequency_days']
    return false if days.zero?

    rows = JrcRelationship::Survey.where(account_id: @account.id).where('created_at > ?', days.days.ago)
                                  .where.not(status: %w[failed blocked unknown])
    rows.exists?(frequency_identity(rule, origin))
  end

  def frequency_identity(rule, origin)
    contact_id = { contact_id: origin.contact.id }
    case rule.effective_settings['frequency_scope']
    when 'company' then origin.contact.company_id ? { company_id: origin.contact.company_id } : contact_id
    when 'contact' then contact_id
    else contact_id.merge(kind: rule.definition.kind)
    end
  end

  def build_survey!(rule, origin)
    scheduled_at = JrcRelationship::SurveyModelRuntime.scheduled_at(rule)
    attributes = origin_attributes(origin).merge(policy_attributes(rule))
    if JrcRelationship::SurveyModelRuntime.configuration(rule)
      choice = JrcRelationship::SurveyModelRuntime.channel(rule, origin)
      raise ArgumentError, 'No authorized survey channel' unless choice
      attributes[:rule_snapshot] = attributes[:rule_snapshot].deep_dup
      attributes[:rule_snapshot]['settings'].merge!(choice)
      attributes[:metadata]['survey_trigger'] = @event
    end
    attributes[:metadata]['question'] = rule.definition.questions.first['text']
    attributes.merge!(token_digest: Digest::SHA256.hexdigest(SecureRandom.hex(32)), status: 'scheduled', scheduled_at: scheduled_at,
                      expires_at: scheduled_at + rule.effective_settings['expires_hours'].hours)
    limit_definition_expiry!(attributes, rule.definition)
    JrcRelationship::Survey.create!(attributes)
  end

  def limit_definition_expiry!(attributes, definition)
    until_at = definition.settings['available_until'].presence
    attributes[:expires_at] = [attributes[:expires_at], Time.iso8601(until_at)].min if until_at
  end

  def origin_attributes(origin)
    { account: @account, assignment: origin.assignment, company_id: origin.contact.company_id, contact: origin.contact,
      contract: origin.contract, product: origin.product,
      owner: origin.assignment&.owner, agent_id: source_agent_id, team_id: origin.attributes['team_id'],
      source_type: @source.class.name, source_id: @source.id, cycle_key: @cycle_key,
      metadata: { 'unit_id' => origin.attributes['unit_id'], 'inbox_id' => origin.attributes['inbox_id'],
                  'attendance_origin' => origin.attendance_origin_signature,
                  'commercial_origin' => origin.commercial_origin_signature } }
  end

  def policy_attributes(rule)
    { execution_member_id: rule.execution_member_id, kind: rule.definition.kind, definition: rule.definition, rule: rule,
      rule_version: rule.version, definition_version: rule.definition.version,
      definition_snapshot: rule.definition.snapshot, rule_snapshot: rule.snapshot }
  end

  def source_agent_id
    @source.try(:assignee_id) || @source.try(:accepted_by_agent_id) || @source.try(:assignee_account_user)&.user_id ||
      (@source.user_id if @source.is_a?(JrcCrm::Activity))
  end
end
