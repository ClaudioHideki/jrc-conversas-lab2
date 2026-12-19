# frozen_string_literal: true

# An individual limit can narrow the native authorization, never replace it.
# It belongs to an AccountUser and survives a role edit, not a change of account.
class JrcContactCenter::ModuleAccess
  CATALOG = {
    'attendance' => %w[view create edit delete export],
    'customers' => %w[view create edit delete export],
    'contacts' => %w[view create edit delete export],
    'service_desk' => %w[view create edit delete export approve publish],
    'projects' => %w[view create edit delete export],
    'crm' => %w[view create edit delete export],
    'reports' => %w[view export],
    'settings' => %w[view create edit delete],
    'approvals' => %w[view create edit delete approve publish],
    'pabx' => %w[view create edit delete export],
    'relationship' => %w[view create edit delete export],
    'knowledge' => %w[view create edit delete publish],
    'campaigns' => %w[view create edit delete export publish],
    'sales' => %w[view create edit delete export],
    'operator' => %w[view create edit],
    'flows' => %w[view create edit delete publish],
    'ai' => %w[view create edit delete],
    'meetings' => %w[view create edit delete],
    'call_center' => %w[view create edit delete export approve publish]
  }.transform_values(&:freeze).freeze
  KEYS = CATALOG.flat_map { |name, actions| actions.map { |action| "#{name}.#{action}" } }.freeze
  MODULES = {
    'attendance' => %w[conversations bulk_actions contact_inboxes],
    'customers' => %w[customers companies],
    'contacts' => %w[contacts],
    'service_desk' => %w[jrc_service_desk],
    'crm' => %w[crm],
    'reports' => %w[reports live_reports summary_reports year_in_reviews csat_survey_responses],
    'settings' => %w[settings jrc_broker jrc_broker_live_ingress automation_rules webhooks integrations assignment_policies custom_roles
                     custom_attribute_definitions agent_bots dashboard_apps email_templates],
    'approvals' => %w[approvals],
    'pabx' => %w[call_history sip_credentials telephony_integration call_quality_analyses whatsapp_calling_configurations],
    'relationship' => %w[relationship],
    'knowledge' => %w[articles portals categories],
    'campaigns' => %w[campaigns jrc_campaigns],
    'sales' => %w[sales],
    'operator' => %w[jrc_operator],
    'flows' => %w[jrc_flows jrc_flow_connections jrc_flow_delegation jrc_flow_effects jrc_domain_commands jrc_remote_flows],
    'ai' => %w[jrc_ai jrc_nico jrc_copilot captain],
    'meetings' => %w[jrc_meetings video_conference_settings],
    'call_center' => %w[jrc_contact_center]
  }.flat_map { |name, paths| paths.map { |path| [path, name] } }.to_h.freeze

  def self.blocked?(member, name, action = 'view')
    return false unless member.is_a?(AccountUser) && member.account_id == 1 && member.agent?

    denied = member.jrc_module_limits.fetch('denied', [])
    denied.include?("#{name}.view") || denied.include?("#{name}.#{action}")
  end

  def self.module_for(path)
    return 'projects' if path.start_with?('jrc_projects/')

    MODULES[path.sub(%r{\Aapi/v\d+/accounts/}, '').split('/').first]
  end

  def self.request_actions(controller, action, method)
    return %w[view] if %w[index show filter search active count meta].include?(action)
    return %w[export] if action.match?(/export|download|csv/) || (controller.end_with?('/reports') && %w[agents inboxes teams labels].include?(action))
    return %w[approve] if action.match?(/approv|reject|decid|decision|vote|review_direction/) || controller.end_with?('/decisions', '/votes')
    return %w[publish] if action.match?(/publish|activate|broadcast/) || controller.end_with?('/publications')
    return %w[delete] if method == 'DELETE' || action.match?(/destroy|delete|purge|remove/)
    return %w[create] if %w[create import import_definition duplicate bulk_create reserve prepare_boleto].include?(action)
    return %w[view] if %w[GET HEAD].include?(method)

    %w[edit]
  end

  def self.enforce!(member, path, action, method, params = {})
    return unless member.is_a?(AccountUser) && member.account_id == 1 && member.agent? && member.jrc_module_limits.present?

    name = module_for(path)
    return unless name

    operations = request_actions(path, action, method)
    if path.end_with?('/bulk_actions')
      name = params[:type].to_s.camelize == 'Contact' ? 'contacts' : 'attendance'
      operations = params[:action_name] == 'delete' ? %w[delete] : %w[edit]
    elsif path.end_with?('/articles') && %w[create update].include?(action)
      article = params[:article]
      status = article[:status] if article.is_a?(Hash) || article.is_a?(ActionController::Parameters)
      operations << 'publish' if status.present? && status.to_s != 'draft'
    end
    raise Pundit::NotAuthorizedError if operations.any? { |operation| blocked?(member, name, operation) }
  end

  def initialize(context:, member:)
    @actor = context.fetch(:account_user)
    @account = context.fetch(:account)
    @user = context.fetch(:user)
    @member = member
    @context = context
  end

  def presentation
    { catalog: CATALOG, denied: @member.jrc_module_limits.fetch('denied', []), scope: visible_scope,
      editable: editable?, projects_enabled: @member.jrc_projects_enabled?,
      projects_available: @account.feature_enabled?('jrc_projects'), role: @member.role }
  end

  def update!(values)
    raise Pundit::NotAuthorizedError unless editable?

    denied = values.fetch(:module_denied, @member.jrc_module_limits.fetch('denied', []))
    valid = denied.is_a?(Array) && (denied - KEYS).empty? && denied.uniq.size == denied.size
    raise JrcContactCenter::OperationError, 'invalid_access_authorization' unless valid

    previous = @member.jrc_module_limits.fetch('denied', [])
    enabled = values.fetch(:projects_enabled, @member.jrc_projects_enabled?)
    return if previous.sort == denied.sort && enabled == @member.jrc_projects_enabled?

    validate_restore!(previous - denied)
    raise Pundit::NotAuthorizedError if enabled != @member.jrc_projects_enabled? && !@account.feature_enabled?('jrc_projects')

    changes = { 'module_denied' => [previous, denied.sort], 'projects_enabled' => [@member.jrc_projects_enabled?, enabled] }
    @member.update!(jrc_module_limits: { 'denied' => denied.sort, 'revision' => SecureRandom.uuid }, jrc_projects_enabled: enabled)
    Audited::Audit.create!(auditable: @member, associated: @account, user: @user, action: 'update',
                           audited_changes: changes, comment: 'control_desk_module_access_v1')
  end

  private

  def visible_scope
    return {} unless editable?

    coverage = JrcContactCenter::CorporateCoverage.new(account: @account, user: @member.user)
    access = JrcContactCenter::AccessScope.new(user_context: { account: @account, user: @member.user, account_user: @member })
    teams = @account.teams.joins(:team_members).where(team_members: { user_id: @member.user_id })
    { companies: @account.master_companies.where(id: coverage.company_ids).order(:name).pluck(:name),
      units: @account.jrc_crm_business_units.where(id: coverage.unit_ids).order(:name).pluck(:name),
      teams: teams.order(:name).pluck(:name), queues: access.queues.where(id: access.queue_ids).order(:name).pluck(:name),
      extensions: @account.sip_credentials.where(user: @member.user).pluck(:extension), portfolios: portfolios }
  end

  def portfolios
    return [] unless @account.feature_enabled?('jrc_relationship')

    context = JrcRelationship::Context.new(@actor)
    JrcRelationship::PortfolioGroupScope.resolve(context).where(owner_id: @member.user_id).order(:name).pluck(:name)
  rescue Pundit::NotAuthorizedError
    []
  end

  def editable?
    return false unless @account.id == 1 && @member.account_id == @account.id && @member.agent? && @member.user_id != @user.id
    return false if @member.user.is_a?(SuperAdmin) || @actor.custom_role_id.present?
    return false unless @actor.administrator? && @actor.account_id == @account.id && @actor.user_id == @user.id
    return false unless @account.active? && @account.feature_enabled?('jrc_contact_center') && @user.active_for_authentication?
    return false if JrcContactCenter::OrganizationalScope.new(account: @account, account_user: @actor).restricted?

    @user.is_a?(SuperAdmin) || JrcContactCenter::ModulePolicy.new(@context, :contact_center).administer?
  end

  def validate_restore!(restored)
    return if restored.empty? || @user.is_a?(SuperAdmin)

    actor = JrcContactCenter::ModulePolicy.new(@context, :contact_center)
    if restored.include?('call_center.view')
      preview = @member.dup
      preview.id = @member.id
      preview.jrc_module_limits = {}
      target = { account: @account, account_user: preview, user: @member.user }
      rights = JrcContactCenter::ModulePolicy.new(target, :contact_center).effective_permissions
      JrcContactCenter::GrantGuard.check!(actor: @user, account: @account, proposed: rights)
    end
    raise Pundit::NotAuthorizedError if restored.include?('call_center.publish') && !actor.publish?
    raise Pundit::NotAuthorizedError if restored.include?('call_center.approve') && !actor.approve?
    return unless restored.intersect?(%w[approvals.approve approvals.view])

    rights = @member.permissions & JrcApprovals::Authorization::PERMISSIONS
    raise Pundit::NotAuthorizedError unless (rights - @actor.permissions).empty?
  end
end
