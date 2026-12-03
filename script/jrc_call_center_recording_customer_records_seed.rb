# frozen_string_literal: true

# Data and explicit rights belong only to the original owned browser fixture.
# No provider, customer environment, user profile or operational policy is configured.
class JrcContactCenter::SyntheticRecordingCustomerRecordsSeed
  def self.call(account:, operator:, viewer:, record:)
    owned!(account, operator, viewer, record)
    account.enable_features!('jrc_crm')
    rights = %w[jrc_crm jrc_service_desk_history_view]
    operator.custom_role.update!(permissions: (operator.custom_role.permissions + rights).uniq)
    call = JrcContactCenter::CallSession.find_by!(account: account, external_session_id: record.external_unique_id)
    contact = account.contacts.find(call.contact_id)
    commercial!(account, operator, viewer, contact, call).merge(projects!(account, operator, contact))
                                                         .merge(relationship_context: relationship!(account, operator, viewer, contact, call))
  end

  # Additional explicit synthetic rights apply only after the existing owned!
  # guard. No account policy, real user or private project is changed.
  def self.relationship!(account, operator, viewer, contact, call)
    account.enable_features!('jrc_relationship')
    rights = %w[jrc_relationship_view jrc_relationship_manage]
    operator.custom_role.update!(permissions: (operator.custom_role.permissions + rights).uniq)
    operator.update!(crm_enabled: true)
    business = account.jrc_crm_business_units.find(call.current_unit.settings.fetch('business_unit_id'))
    values = { account: account, owner: operator.user, business_unit: business, status: 'active' }
    relationship_portfolios!(values, viewer, contact)
  end

  def self.relationship_portfolios!(values, viewer, contact)
    selected = JrcRelationship::Assignment.create!(**values, contact: contact)
    named_portfolio_groups!(values, selected)
    hidden = JrcRelationship::Assignment.create!(**values, owner: viewer.user, company_id: contact.company_id)
    { assignment_id: selected.id.to_s, private_assignment_id: hidden.id.to_s, authorized_count: 1, named_group_count: 2,
      contact_id: contact.id.to_s, company_id: contact.company_id.to_s, business_unit_id: values.fetch(:business_unit).id.to_s }
  end

  def self.named_portfolio_groups!(values, assignment)
    2.times do |index|
      attributes = values.except(:status).merge(name: "SYNTHETIC recording group #{index}", status: 'active', visibility: 'private')
      group = JrcRelationship::PortfolioGroup.create!(attributes)
      group.customer_links.create!(account: values.fetch(:account), assignment: assignment, active: true)
    end
  end

  def self.commercial!(account, operator, viewer, contact, call)
    stage = stage!(account)
    business = account.jrc_crm_business_units.find(call.current_unit.settings.fetch('business_unit_id'))
    attributes = { account: account, owner: operator.user, contact: contact, company_id: contact.company_id,
                   pipeline: stage.pipeline, stage: stage, business_unit_id: business.id }
    records = Array.new(26) { |index| deal!(attributes, "SYNTHETIC context opportunity #{index + 1}") }
    private_record = deal!(attributes.merge(owner: viewer.user), 'SYNTHETIC PRIVATE other-owner opportunity')
    { contact_id: contact.id.to_s, deal_ids: records.map { |row| row.id.to_s },
      private_deal_id: private_record.id.to_s, private_title: private_record.title }
  end

  def self.projects!(account, operator, contact)
    owner = account.account_users.where(role: :administrator).where.not(id: operator.id).sole
    JrcServiceDesk::NativeExecutionContext.with(account: account, account_user: owner, user: owner.user) do
      attributes = { name: 'SYNTHETIC context permitted project', visibility: 'private', contact_id: contact.id }
      allowed = JrcProjects::Projects::Create.call(account: account, actor: owner.user, attributes: attributes, idempotency_key: SecureRandom.uuid)
      attributes = attributes.merge(name: 'SYNTHETIC context PRIVATE excluded project')
      hidden = JrcProjects::Projects::Create.call(account: account, actor: owner.user, attributes: attributes, idempotency_key: SecureRandom.uuid)
      JrcProjects::ProjectMember.create!(account: account, project: allowed, user: operator.user, role: 'member')
      { project_id: allowed.id.to_s, project_title: allowed.name, private_project_id: hidden.id.to_s, private_project_title: hidden.name }
    end
  end

  def self.stage!(account)
    pipeline = JrcCrm::Pipeline.create!(account: account, name: 'SYNTHETIC recording context',
                                        key: 'synthetic-recording-context', position: 1, active: true)
    JrcCrm::Stage.create!(account: account, pipeline: pipeline, name: 'SYNTHETIC context stage', key: 'synthetic-context',
                          position: 0, active: true, probability: 0, is_terminal: false, is_won: false, is_lost: false)
  end

  def self.deal!(attributes, title)
    JrcCrm::Deal.create!(**attributes, title: title, status: 'open', value_cents: 0, currency: 'BRL')
  end

  def self.owned_runtime?(config)
    [Rails.env.test?, ENV['GITHUB_ACTIONS'] == 'true', ENV['RUNNER_ENVIRONMENT'] == 'github-hosted',
     %w[codex/call-center-control-desk-20261116 codex/control-desk-homologacao-20261202].include?(ENV.fetch('GITHUB_REF_NAME', nil)),
     config.configuration_hash[:host] == '127.0.0.1', ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15',
     JrcContactCenter::SyntheticRecordingsSeed.owned_database?(config)].all?
  end

  def self.owned!(account, operator, viewer, record)
    config = ApplicationRecord.connection_db_config
    raise 'Owned recording customer context runner required' unless owned_runtime?(config)

    marker = account.reload.settings.fetch(JrcContactCenter::SyntheticRecordingsSeed::MARKER)
    account_id = account.id
    account_name = account.name
    ids = marker.fetch('record_ids')
    identities = [account_name.start_with?('SYNTHETIC pause '), account_name.end_with?('-recordings'),
                  marker.fetch('source_sha') == ENV.fetch('GITHUB_SHA'), ids.uniq.length == 24,
                  operator.account_id == account_id, viewer.account_id == account_id,
                  record.account_id == account_id, ids.include?(record.id), operator.agent?]
    raise 'Exact owned recording customer context identities required' unless identities.all?
  end
  private_class_method :commercial!, :owned!, :owned_runtime?, :stage!, :deal!, :projects!, :relationship!, :relationship_portfolios!,
                       :named_portfolio_groups!
end
