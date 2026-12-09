# frozen_string_literal: true

class JrcServiceDesk::AutomaticSurveySettings
  CHANNELS = %w[email whatsapp].freeze
  attr_reader :context, :unit

  def initialize(user_context, unit_id)
    @operational = JrcServiceDesk::OperationalContext.new(user_context)
    raise Pundit::NotAuthorizedError unless @operational.administrator?

    @unit = @operational.unit_scope.find(JrcServiceDesk::Input.id(unit_id))
    @context = JrcRelationship::Context.new(@operational.account_user)
    raise Pundit::NotAuthorizedError unless context.policy.configure?
  end

  def present
    row = rule
    config = row&.settings&.fetch('automatic_service_desk') || {}
    { unit_id: unit.id.to_s, enabled: row&.active? || false, version: row&.version || 0,
      definition_id: (row&.definition_id || definitions.where(kind: 'csat').first&.id)&.to_s,
      channel: config.fetch('channel', 'email'), inbox_ids: config.fetch('inboxes', {}).transform_values(&:to_s),
      require_contact_consent: config.fetch('require_contact_consent', true),
      automation_enabled: JrcRelationship::SurveyEngine.enabled?(context.account),
      models: definitions.order(:name).map { |item| { id: item.id.to_s, name: item.name, kind: item.kind } },
      inboxes: inboxes.order(:name).filter_map { |inbox| inbox_option(inbox) } }
  end

  def save!(values)
    enabled = values.fetch('enabled')
    channel = values.fetch('channel')
    raise ArgumentError unless [true, false].include?(enabled) && (CHANNELS + ['auto']).include?(channel)

    context.account.with_lock do
      current = rule
      raise ActiveRecord::StaleObjectError.new(current || unit, 'update') unless
        (current&.version || 0) == JrcServiceDesk::Input.version(values.fetch('version'))

      routes = authorized_routes(values.fetch('inbox_ids', {}), channel)
      definition = selected_definition(values['definition_id'], current)
      validate_publication!(enabled, channel, routes)
      settings = configuration(definition, channel, routes)
      if current&.settings&.dig('automatic_service_desk', 'require_contact_consent') == false
        settings.fetch('automatic_service_desk')['require_contact_consent'] = false
      end
      next if unchanged?(current, enabled, definition, settings)

      administration.save(kind: 'rules', id: current&.id, expected_version: current&.version, automatic_unit: unit,
        attributes: { name: 'Pesquisa automática do Service Desk', automatic_unit_id: unit.id,
                      definition_id: definition.id, active: enabled, settings: settings,
                      matchers: { 'source_type' => 'JrcServiceDesk::Ticket', 'unit_id' => unit.id } })
    end
    present
  end

  def policy!(company_id)
    company = authorize_company!(company_id)
    present_policy(JrcRelationship::SurveyCompanyPolicy.find_by(account: context.account, company: company))
  end

  def save_policy!(company_id, values)
    company = authorize_company!(company_id)
    enabled = values.fetch('transactional')
    reference = values.fetch('approval_reference', '').to_s.strip
    raise ArgumentError unless [true, false].include?(enabled) && (!enabled || reference.present?)

    context.account.with_lock do
      row = JrcRelationship::SurveyCompanyPolicy.find_or_initialize_by(account: context.account, company: company)
      before = present_policy(row)
      row.update!(transactional: enabled, approval_reference: reference, approved_by: context.user)
      context.audit!(row, before: before, after: present_policy(row), action: 'survey_company_policy_changed')
      present_policy(row)
    end
  end

  def links(query)
    scope = survey_links.order(id: :desc)
    scope = scope.where(source_id: JrcServiceDesk::Input.id(query)) if query.present?
    scope.limit(25).map do |survey|
      { id: survey.id.to_s, ticket_id: survey.source_id.to_s, status: survey.status, revoked: survey.link_revoked_at.present?,
        retryable: retryable?(survey),
        created_at: survey.created_at.iso8601 }
    end
  end

  def revoke!(id)
    row = survey_links.find(JrcServiceDesk::Input.id(id))
    row.with_lock do
      next if row.link_revoked_at

      row.update!(link_revoked_at: Time.current)
      context.audit!(row, after: { revoked_at: row.link_revoked_at.iso8601, ticket_id: row.source_id }, action: 'survey_link_revoked')
    end
  end

  def retry!(id)
    row = survey_links.find(JrcServiceDesk::Input.id(id))
    row.with_lock do
      raise ArgumentError unless retryable?(row)

      row.update!(status: 'scheduled', scheduled_at: Time.current, failure_code: nil)
      context.audit!(row, action: 'survey_dispatch_requeued', after: { ticket_id: row.source_id })
    end
    JrcRelationship::SurveyDispatchJob.perform_later(row.id)
  end

  private

  def retryable?(survey)
    survey.status == 'blocked' && survey.failure_code == 'channel_unavailable' && survey.attempts.zero? &&
      !survey.closed_for_response? && !survey.metadata.key?('sent_message_id')
  end

  def unchanged?(current, enabled, definition, settings)
    current && current.active? == enabled && current.definition_id == definition.id && current.settings == settings
  end

  def configuration(definition, channel, routes)
    candidate = definition.settings.dig('service_desk_model', 'channels', 'whatsapp', 'whatsapp_template')
    templates = if candidate && routes['whatsapp'].to_s == candidate['inbox_id'].to_s
                  { 'whatsapp' => candidate }
                else
                  {}
                end
    { 'automatic_service_desk' => { 'operator_id' => unit.operator_company_id, 'channel' => channel,
                                    'inboxes' => routes, 'templates' => templates } }
  end

  def validate_publication!(enabled, channel, routes)
    return unless enabled

    raise ArgumentError unless JrcRelationship::SurveyEngine.enabled?(context.account)
    raise ArgumentError unless channel == 'auto' ? routes.any? : routes.key?(channel)
  end

  def rule
    JrcRelationship::SurveyRule.find_by(account: context.account, automatic_unit_id: unit.id)
  end

  def definitions
    JrcRelationship::SurveyDefinition.where(account: context.account, status: 'active').where(
      "NOT jsonb_exists(settings, 'service_desk_model') OR settings->'service_desk_model'->>'unit_id' = ?", unit.id.to_s
    )
  end

  def selected_definition(id, current)
    return definitions.find(JrcServiceDesk::Input.id(id)) if id.present?
    return current.definition if current&.definition&.status == 'active'

    definitions.where(kind: 'csat').first || default_definition!
  end

  def default_definition!
    administration.save(kind: 'definitions', attributes: { name: 'Satisfação com o atendimento', code: "sd_default_csat_#{SecureRandom.hex(6)}",
      status: 'active', kind: 'csat', settings: { 'low_threshold' => 4 },
      questions: [{ 'key' => 'score', 'type' => 'scale', 'text' => 'Qual foi sua satisfação com o atendimento?',
                    'min' => 1, 'max' => 5, 'required' => true }] })
  end

  def inboxes
    context.account.inboxes.includes(:channel)
  end

  def authorized_routes(values, channel)
    choices = JrcServiceDesk::Input.attributes(values, CHANNELS)
    choices.select { |kind, id| id.present? && (channel == 'auto' || channel == kind) }.transform_keys(&:to_s).to_h do |kind, id|
      inbox = inboxes.find(JrcServiceDesk::Input.id(id))
      raise Pundit::NotAuthorizedError unless JrcServiceDesk::NotificationEngine.channel(inbox) == kind

      [kind, inbox.id]
    end
  end

  def inbox_option(inbox)
    channel = JrcServiceDesk::NotificationEngine.channel(inbox)
    { id: inbox.id.to_s, name: inbox.name, channel: channel } if channel
  end

  def authorize_company!(company_id)
    id = JrcServiceDesk::Input.id(company_id)
    context.authorize_configuration_scope!("company:#{id}")
    context.account.master_companies.where(active: true).find(id)
  end

  def present_policy(row)
    { transactional: row&.transactional? || false, approval_reference: row&.approval_reference.to_s }
  end

  def survey_links
    tickets = JrcServiceDesk::TicketPolicy::Scope.new(@operational.to_h, JrcServiceDesk::Ticket)
                                               .resolve_for('customers_view').where(unit_id: unit.id)
    JrcRelationship::Survey.where(account: context.account, automatic_service_desk: true, source_id: tickets.select(:id),
                                 responded_at: nil)
  end

  def administration
    @administration ||= JrcRelationship::SurveyAdministration.new(context)
  end
end
