# frozen_string_literal: true

class JrcServiceDesk::LifecycleTransitionService < JrcServiceDesk::BaseService
  FIELDS = %w[rule_key expected_lock_version expected_policy_version_id reason_code closing_reason note solution evidence_note_ids fields operational_closure].freeze
  def call(ticket_id:, attributes:, idempotency_key:, execution_command: nil)
    data = JrcServiceDesk::Input.attributes(attributes, FIELDS)
    key = JrcServiceDesk::Input.request_key(idempotency_key)
    expected = JrcServiceDesk::Input.version(data.fetch('expected_lock_version'))
    expected_policy = JrcServiceDesk::Input.id(data.fetch('expected_policy_version_id'))
    normalized = normalize(data)
    fingerprint = JrcServiceDesk::CanonicalJson.digest(normalized)
    result = with_ticket(ticket_id, :show?) do |ticket|
      Pundit.authorize(context.to_h, ticket, :apply?, policy_class: JrcServiceDesk::LifecycleActionPolicy)
      if JrcServiceDesk::HistoryProjection.protected_input?(normalized) && !JrcServiceDesk::TicketPolicy.new(context.to_h, ticket).view_notes?
        raise Pundit::NotAuthorizedError, 'Protected lifecycle content requires note visibility'
      end

      prior = ticket.lifecycle_transitions.find_by(actor_membership_id: actor_membership.id, request_key: key)
      if prior
        manual = normalized['operational_closure'] == true && !execution_command &&
          %w[resolve close].include?(prior.action) && JrcServiceDesk::OperationalClosure.allowed?(context, ticket)
        raise Pundit::NotAuthorizedError unless manual || JrcServiceDesk::LifecycleActionPolicy.new(context.to_h, ticket).action?(prior.action)

        prior_rule = prior.lifecycle_policy_version.rules.rule(prior.rule_key)
        if !execution_command && (manual || prior.action == 'close' || prior.payload.key?('closing_reason'))
          prior_rule = JrcServiceDesk::OperationalClosure.rule(prior_rule, context, ticket, unrestricted: manual)
        end
        verify_allowed_role!(prior_rule)
        raise JrcServiceDesk::IdempotencyConflict, 'Transition key reused for different input' unless prior.fingerprint == fingerprint

        next prior
      end
      verify_version!(ticket, expected)
      version = JrcServiceDesk::LifecycleSelector.new(ticket).applicable
      raise Pundit::NotAuthorizedError, 'No applicable lifecycle policy' unless version
      raise JrcServiceDesk::IdempotencyConflict, 'Policy selection changed; reload' unless version.id == expected_policy

      revision = JrcServiceDesk::ClosureRevisionBinding.new(ticket, version)
      # Legacy clients may send the same reason only in the configured fields.
      # Normalize after the replay fingerprint, preserving pre-upgrade request keys.
      if !normalized.key?('closing_reason') && normalized.dig('fields', 'closing_reason')
        normalized['closing_reason'] = normalized.dig('fields', 'closing_reason')
      end
      rule = revision.rule(version.rules.rule(normalized.fetch('rule_key')))
      rule = JrcServiceDesk::OperationalClosure.prepare(rule, normalized, context, ticket, automated: execution_command.present?)
      manual = normalized['operational_closure'] == true && !execution_command

      verify_allowed_role!(rule)
      raise Pundit::NotAuthorizedError unless manual || JrcServiceDesk::LifecycleActionPolicy.new(context.to_h, ticket).action?(rule.fetch('action'))
      unless JrcServiceDesk::LifecycleActionPolicy.new(context.to_h, ticket).requirements_allowed?(rule.fetch('requirements'))
        raise Pundit::NotAuthorizedError, 'Required lifecycle evidence is outside the permitted content scope'
      end

      now = Time.current
      target = validate_transition!(ticket, version, rule)
      validate_service_approval!(ticket, rule) unless manual
      version.rules.validate_payload!(rule, normalized, classified: ticket.category_id.present?)
      verify_evidence!(ticket, normalized['evidence_note_ids'])
      origin = JrcServiceDesk::NativeMutationOrigin.new(context: context, ticket: ticket, tool: 'transition_service_ticket',
                                                        attributes: data, command: execution_command).call(request_key: key)
      reason = rule['action'] == 'pause' ? version.rules.reason(normalized['reason_code'], target.id) : nil
      raise ArgumentError, 'Reason only applies to pause' if rule['action'] != 'pause' && normalized['reason_code']

      reopening = if rule['action'] == 'reopen'
                    anchor_action = version.definition.fetch('reopen').fetch('anchor_action')
                    anchor = ticket.lifecycle_transitions.where(action: anchor_action).order(occurred_at: :desc, id: :desc).first
                    version.rules.reopen_check!(now: now, anchor: anchor&.occurred_at)
                  end
      unless ticket.lifecycle_policy_version_id
        ticket.lifecycle_policy_version = version
        ticket.save!
        append_event!(ticket, 'lifecycle_policy_bound', 'policy_version_id' => version.id, 'version' => version.version, 'digest' => version.digest)
      end
      sla = JrcServiceDesk::LifecycleClocks.new(ticket: ticket, version: version, actor: actor_membership, now: now, closure_rules: revision.closure_rules)
                                           .run!(rule: rule, reason: reason, reopening: reopening, operational_closure: manual)
      closure_revision = revision.projection
      previous = persist_status!(ticket, target, now)
      transition = ticket.lifecycle_transitions.create!(
        account: context.account, unit: ticket.unit,
        lifecycle_policy_version: version, actor_membership: actor_membership, from_status: previous, to_status: target,
        action: rule['action'], rule_key: rule['key'], request_key: key, fingerprint: fingerprint, occurred_at: now,
        payload: transition_payload(normalized, previous, target, version, sla).merge('origin' => origin, 'closure_revision' => closure_revision&.stringify_keys)
      )
      append_transition_event!(ticket, transition, previous, sla)
      audit_closure!(ticket, transition) if transition.action == 'close'
      transition
    end
    dispatch_closure_hooks(result)
    result
  end

  private

  def audit_closure!(ticket, transition)
    metadata = { namespace: 'jrc_sd_operational_closure_v1', account_id: ticket.account_id, unit_id: ticket.unit_id,
                 ticket_id: ticket.id, transition_id: transition.id, account_user_id: actor_membership.account_user_id,
                 occurred_at: transition.occurred_at.iso8601(6),
                 closing_reason_sha256: Digest::SHA256.hexdigest(transition.payload['closing_reason'].to_s) }
    Audited::Audit.create!(auditable: ticket, associated: ticket.unit, user: context.user, action: 'close',
                           audited_changes: { 'status_id' => [transition.from_status_id, transition.to_status_id] },
                           comment: JrcServiceDesk::CanonicalJson.dump(metadata), request_uuid: SecureRandom.uuid)
  end

  def verify_allowed_role!(rule)
    roles = rule['allowed_account_roles']
    raise Pundit::NotAuthorizedError if roles && !roles.include?(context.account_user.role)
  end

  def transition_payload(normalized, previous, target, version, sla)
    normalized.except('expected_lock_version', 'expected_policy_version_id').merge(
      'from_phase' => previous.phase, 'to_phase' => target.phase, 'policy_digest' => version.digest,
      'policy_version' => version.version, 'sla' => sla
    )
  end

  def persist_status!(ticket, target, now)
    previous = ticket.status
    ticket.status = target
    ticket.save!
    JrcServiceDesk::OlaTracker.sync!(ticket, now: now)
    previous
  end

  def append_transition_event!(ticket, transition, previous, sla)
    version = transition.lifecycle_policy_version
    data = { 'transition_id' => transition.id, 'action' => transition.action,
             'from_status_id' => previous.id, 'to_status_id' => transition.to_status_id,
             'policy_version_id' => version.id,
             'policy_version' => version.version, 'cycle_id' => sla['cycle_id'],
             'origin' => transition.payload['origin'] }
    data['closing_reason'] = transition.payload['closing_reason'] if transition.payload.key?('closing_reason')
    origin = automatic_survey_origin(ticket) if transition.action == 'close'
    data['survey_origin'] = origin if origin
    append_event!(ticket, 'lifecycle_transitioned', data)
  end

  def automatic_survey_origin(ticket)
    policy = JrcRelationship::AutomaticServiceDeskSurvey.rule_for(ticket)
    return unless policy&.active? && JrcRelationship::SurveyEngine.enabled?(ticket.account)

    { 'requester_id' => ticket.requester_id, 'company_id' => ticket.company_id || ticket.requester.company_id,
      'operator_id' => ticket.operator_company_id, 'team_id' => ticket.team_id,
      'agent_id' => ticket.assignee_account_user&.user_id || context.user.id,
      'rule_id' => policy.id, 'rule_version' => policy.version }
  end

  def validate_service_approval!(ticket, rule)
    return unless %w[resolve close].include?(rule['action']) && ticket.service&.approval_required?

    cycle_start = ticket.lifecycle_transitions.where(action: 'reopen').maximum(:occurred_at) || ticket.opened_at
    approvals = ticket.ticket_approvals.where('created_at >= ?', cycle_start)
    approved = approvals.exists?(status: 'approved') && !approvals.exists?(status: %w[pending rejected returned])
    raise ArgumentError, 'The current service cycle requires an approved decision' unless approved
  end

  def dispatch_closure_hooks(result)
    dispatch_survey(result) if %w[resolve close].include?(result.action)
    trigger = { 'close' => 'closed', 'reopen' => 'reopened' }[result.action]
    return unless trigger

    JrcNico::Helpdesk::Capture.call(ticket: result.ticket, trigger: trigger,
                                    origin_key: "sd:transition:#{result.id}", member: actor_membership.account_user)
  rescue StandardError => error
    # The native transition already committed. An optional integration must not
    # turn a completed closure into a failed request or grant that integration access.
    Rails.logger.error("service_desk_closure_hook_failed transition=#{result.id} class=#{error.class.name}")
  end

  def dispatch_survey(result)
    ticket = result.ticket
    return if JrcRelationship::AutomaticServiceDeskSurvey.rule_for(ticket)

    reopening = ticket.lifecycle_transitions.where(action: 'reopen').order(:id).last
    JrcRelationship::SurveyClosureJob.perform_later(
      ticket.class.name, ticket.id, "service-desk:ticket:#{ticket.id}:cycle:#{reopening&.id || 'initial'}"
    )
  rescue StandardError => error
    # Closing the ticket must not turn into a failed request after the transition
    # committed merely because the asynchronous survey queue is unavailable.
    Rails.logger.error("survey_closure_enqueue_failed ticket=#{ticket.id} class=#{error.class.name}")
  end

  def normalize(data)
    result = JrcServiceDesk::CanonicalJson.normalize(data)
    if result.key?('operational_closure') && ![true, false].include?(result['operational_closure'])
      raise ArgumentError, 'Operational closure must be boolean'
    end
    result['expected_lock_version'] = JrcServiceDesk::Input.version(result.fetch('expected_lock_version'))
    result['expected_policy_version_id'] = JrcServiceDesk::Input.id(result.fetch('expected_policy_version_id'))
    result['evidence_note_ids'] ||= []
    raise ArgumentError unless result['evidence_note_ids'].is_a?(Array)

    result['evidence_note_ids'] = result['evidence_note_ids'].map { |id| JrcServiceDesk::Input.id(id) }
    result['fields'] ||= {}
    result
  end

  def validate_transition!(ticket, version, rule)
    raise ArgumentError, 'Transition not allowed from current status' unless rule['from_status_ids'].include?(ticket.status_id)

    target = reference(JrcServiceDesk::TicketStatus, rule.fetch('to_status_id'), ticket.unit)
    [ticket.status, target].each do |status|
      unless version.status_phases[status.id.to_s] == status.phase && status.active?
        raise ArgumentError, 'Status semantics changed since policy publication'
      end
    end
    target
  end

  def verify_evidence!(ticket, ids)
    ids.each do |id|
      note = ticket.ticket_notes.where(account_id: context.account.id, unit_id: ticket.unit_id).find(id)
      authorize!(note, :show?)
    end
  end
end
