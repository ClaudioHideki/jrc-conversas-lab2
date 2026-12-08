# The configured scope is the service principal. It has no human login and can
# only enroll a committed closure or resolve its exact requester and send route.
class JrcRelationship::AutomaticServiceDeskSurvey
  SOURCE = 'JrcServiceDesk::Ticket'.freeze
  CHANNELS = %w[email whatsapp].freeze
  attr_reader :ticket, :rule, :event, :account

  def initialize(ticket, rule, event)
    @ticket = ticket
    @rule = rule
    @event = event
    @account = ticket.account
    @settings = rule.settings.fetch('automatic_service_desk')
  end

  def self.rule_for(ticket)
    JrcRelationship::SurveyRule.find_by(account_id: ticket.account_id, automatic_unit_id: ticket.unit_id)
  end

  def transition
    return @transition if defined?(@transition)

    @transition = ticket.lifecycle_transitions.find_by(account_id: account.id, unit_id: ticket.unit_id,
      id: event&.data&.dig('transition_id'), action: 'close')
  end

  def cycle_key
    reopening = ticket.lifecycle_transitions.where(action: 'reopen').where('id < ?', transition.id).maximum(:id)
    "service-desk:ticket:#{ticket.id}:cycle:#{reopening || 'initial'}"
  end

  def contact
    @contact ||= account.contacts.find_by(id: ticket.requester_id)
  end

  def company_id
    ticket.company_id || contact&.company_id
  end

  def scope_valid?
    unit = ticket.unit
    unit&.active? && unit.account_id == account.id && unit.operator_company.active? &&
      unit.operator_company.account_id == account.id && rule.automatic_unit_id == unit.id &&
      unit.operator_company_id.to_s == @settings['operator_id'].to_s &&
      account.feature_enabled?('jrc_service_desk') && account.feature_enabled?('jrc_customer_master') &&
      !ticket.status.phase.in?(%w[cancelled canceled])
  end

  def event_valid?
    event && event.event_type == 'lifecycle_transitioned' && event.data['action'] == 'close' &&
      event.account_id == account.id && event.ticket_id == ticket.id && event.unit_id == ticket.unit_id &&
      event.created_at >= rule.updated_at && JrcRelationship::SurveyEventSource.operational?(event) &&
      transition&.payload&.dig('to_phase') == 'closed' && event.data.dig('survey_origin', 'rule_id') == rule.id &&
      event.data.dig('survey_origin', 'rule_version') == rule.version
  end

  def recipient_blocker
    return 'contact_missing' unless contact
    return 'contact_blocked' if contact.blocked?
    return 'recipient_changed' if JrcBroker::GroupContactAccess.new(account: account, user: nil).group?(contact)
    return 'recipient_changed' if event && !original_recipient?
    return 'recipient_changed' if contact.company_id && contact.company_id != company_id
    return 'company_unavailable' if company_id && !JrcCustomers::Company.exists?(account: account, id: company_id, active: true)

    flags = contact.custom_attributes.to_h
    return 'contact_opted_out' if flags['survey_consent'] == false || %w[survey_opt_out do_not_contact unsubscribed].any? { |key| flags[key] == true }
    return if flags['survey_consent'] == true
    return if company_id && JrcRelationship::SurveyCompanyPolicy.exists?(account: account, company_id: company_id, transactional: true)

    'consent_missing'
  end

  def routes
    channels = @settings['channel'] == 'auto' ? CHANNELS : [@settings['channel']]
    candidates = channels.filter_map do |channel|
      inbox = account.inboxes.find_by(id: @settings.dig('inboxes', channel))
      next unless inbox && JrcServiceDesk::NotificationEngine.channel(inbox) == channel
      next unless recipient_address(channel)

      { 'channel' => channel, 'delivery_inbox_id' => inbox.id, 'whatsapp_template' => eligible_template(inbox, channel) }.compact
    end
    return candidates unless @settings['channel'] == 'auto'

    preferred = linked_conversations.includes(inbox: :channel).order(last_activity_at: :desc, id: :desc).limit(25)
                                    .filter_map { |row| JrcServiceDesk::NotificationEngine.channel(row.inbox) }.uniq
    candidates.sort_by { |route| preferred.index(route['channel']) || CHANNELS.size }
  end

  def conversation(route, create: false)
    inbox = account.inboxes.find_by(id: route['delivery_inbox_id'])
    channel = route['channel']
    return unless inbox && @settings.dig('inboxes', channel).to_s == inbox.id.to_s && JrcServiceDesk::NotificationEngine.channel(inbox) == channel

    address = recipient_address(channel)
    return unless address
    return if route['whatsapp_template'] && route['whatsapp_template'] != eligible_template(inbox, channel)

    # Once a native message exists, the provider boundary checks that exact row.
    rows = account.conversations.where(contact_id: contact.id, inbox_id: inbox.id)
    return verified(rows.find_by(id: route['conversation_id']), channel, address, route) if route['conversation_id']

    linked = linked_conversations.where(inbox_id: inbox.id)
    found = (linked.order(id: :desc).to_a + rows.order(last_activity_at: :desc, id: :desc).limit(25).to_a).uniq.find do |row|
      verified(row, channel, address, route)
    end
    return found if found || !create || !creatable?(inbox, channel, route)

    binding = inbox.contact_inboxes.create_or_find_by!(source_id: native_source(inbox, address)) { |row| row.contact = contact }
    return unless binding.contact_id == contact.id

    ConversationBuilder.new(params: {}, contact_inbox: binding).perform
  end

  def user
    nil
  end

  def audit!(survey, after:, action:)
    JrcCustomers::Audit.record!(account: account, actor: nil, resource: survey, event_type: 'relationship_updated',
      to_value: after, metadata: { action: action, principal: 'service_desk_survey', rule_id: rule.id,
                                  unit_id: ticket.unit_id, operator_id: ticket.operator_company_id, company_id: company_id })
  end

  private

  def original_recipient?
    snapshot = event.data.fetch('survey_origin')
    snapshot['requester_id'] == contact.id && snapshot['company_id'] == company_id &&
      snapshot['operator_id'] == ticket.operator_company_id
  end

  def linked_conversations
    links = ticket.ticket_conversations.where(account_id: account.id, unit_id: ticket.unit_id)
    account.conversations.where(id: links.select(:conversation_id), contact_id: contact.id)
  end

  def recipient_address(channel)
    return unless JrcServiceDesk::ContactNotificationPreferences.channels(contact).include?(channel)

    address = JrcServiceDesk::RequesterContactDetails.notification_recipient(contact, channel)
    return contact.email if channel == 'email' && address.present? && address == contact.email
    return unless channel == 'whatsapp' && address.present? && address == contact.phone_number

    JrcCustomers::Identity.phone(address, country: 'BR')
  end

  def eligible_template(inbox, channel)
    config = @settings.dig('templates', channel)
    return unless config && contact.custom_attributes['whatsapp_opt_in'] == true
    return unless config['inbox_id'].to_s == inbox.id.to_s

    selection = JrcRelationship::SurveyTemplateSelection.new(account_id: account.id, inbox: inbox, params: config['template_params'])
    return unless selection.fingerprint == config['template_fingerprint']
    return unless config['content'].to_s.include?(JrcRelationship::SurveyRuleTemplate::LINK_MARKER)
    return unless selection.body_texts.any? { |text| text.to_s.include?(JrcRelationship::SurveyRuleTemplate::LINK_MARKER) }

    config
  rescue ArgumentError, KeyError
    nil
  end

  def verified(conversation, channel, address, route)
    return unless conversation && conversation.contact_inbox.contact_id == contact.id
    inbox = conversation.inbox
    source = conversation.contact_inbox.source_id
    return unless inbox.api? ? broker_route?(conversation, address) : source == native_source(inbox, address)
    return unless email_ready?(inbox) if channel == 'email'

    conversation if conversation.can_reply? || route['whatsapp_template'].present?
  end

  def broker_route?(conversation, address)
    return false if conversation.additional_attributes.to_h['jrc_broker_recipient_kind'] == 'GROUP'

    jid = "#{address.delete_prefix('+')}@s.whatsapp.net"
    JrcBrokerHistoryReceipt.current_chats(account).where(inbox_id: conversation.inbox_id, contact_id: contact.id, conversation_id: conversation.id)
                           .exists?(["recipient->>'kind' = 'INDIVIDUAL' AND recipient->>'jid' = ?", jid]) ||
      conversation.contact_inbox.source_id == jid
  end

  def creatable?(inbox, channel, route)
    return email_ready?(inbox) if channel == 'email'

    !inbox.api? && route['whatsapp_template'].present?
  end

  def native_source(inbox, address)
    return address.delete_prefix('+') if inbox.whatsapp?
    return "whatsapp:#{address}" if inbox.twilio?

    address
  end

  def email_ready?(inbox)
    email = inbox.channel
    (email.smtp_enabled? && email.smtp_address.present? && email.smtp_port.to_i.positive?) ||
      (email.imap_enabled? && (email.microsoft? || email.google?) && email.provider_config.to_h['access_token'].present?) || ENV['SMTP_ADDRESS'].present?
  end
end
