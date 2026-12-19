# frozen_string_literal: true

# Refresh the native authenticated identity for each command/policy evaluation.
# This is not a login mechanism. Never accept this context from request parameters.
class JrcServiceDesk::OperationalContext < JrcServiceDesk::AccessContext
  def initialize(native_context)
    @employee_portal = native_context.is_a?(Hash) && native_context[:employee_portal] == true
    @customer_execution = native_context.is_a?(Hash) && native_context[:customer_execution] == true
    refreshed = refresh_identity(native_context)
    super(refreshed)
  end

  def to_h
    value = { account: account, user: user, account_user: account_user }
    value[:employee_portal] = true if employee_portal?
    value[:customer_execution] = true if customer_execution?
    value
  end

  def employee_portal?
    @employee_portal
  end

  def customer_execution?
    @customer_execution
  end

  def native_operator?
    capability?(:module_view)
  end

  def administrator?
    available? && !custom_role_present? && account_user.role == 'administrator'
  end

  def unit_scope
    return JrcServiceDesk::Unit.none unless available?

    units = JrcServiceDesk::Unit.where(account_id: account.id, active: true).joins(:operator_company)
                                .where(jrc_service_desk_operator_companies: { account_id: account.id, active: true })
    units = JrcCrm::CorporateCoverage.new(account: account, user: user).service_desk_units(units)
    units = units.where(id: JrcServiceDesk::EmployeeAccess.unit_ids(self)) if JrcServiceDesk::EmployeeAccess.restricted?(self)
    return units if administrator?

    granted = JrcServiceDesk::UnitMembership.operational.where(account_id: account.id, account_user_id: account_user.id,
                                                               active: true).select(:unit_id)
    units.where(id: granted)
  end

  def view_unit_scope
    unit_scope
  end

  def active_memberships
    return JrcServiceDesk::UnitMembership.none unless available?

    memberships = JrcServiceDesk::UnitMembership.where(account_id: account.id, account_user_id: account_user.id,
                                                       unit_id: unit_scope.select(:id))
    return memberships.operational.where(active: true) unless administrator?

    memberships.where(active: true).or(memberships.where(administrative_actor: true))
  end

  # A preview may use an unsaved audit actor. Only a locked domain command persists it.
  # This row records authorship and never grants an agent access to a unit.
  def actor_for(unit, lock: false)
    raise Pundit::NotAuthorizedError unless native_operator? && unit_allowed?(unit)

    memberships = active_memberships.where(unit_id: unit.id).order(:administrative_actor)
    memberships = memberships.lock('FOR SHARE') if lock
    return memberships.take! unless administrator?

    memberships.first || JrcServiceDesk::UnitMembership.new(account: account, unit: unit, account_user: account_user,
                                                            administrative_actor: true, active: false, availability: 'unavailable')
  end

  def creator_memberships(unit = nil)
    units = unit ? unit.id : unit_scope.select(:id)
    JrcServiceDesk::UnitMembership.where(account_id: account.id, unit_id: units, account_user_id: account_user.id).select(:id)
  end

  def unit_allowed?(unit)
    unit && record_in_account?(unit) && unit_scope.exists?(id: unit.id)
  end

  # Automatic executors still need an explicit operational grant, even when they
  # are native Account administrators allowed to manage tickets manually.
  def operational_unit_allowed?(unit)
    unit_allowed?(unit) && JrcServiceDesk::UnitMembership.operational.where(
      account_id: account.id, account_user_id: account_user.id, unit_id: unit.id, active: true
    ).exists?
  end

  def native_team_ids
    return Team.none.select(:id) unless available?

    Team.where(account_id: account.id, id: TeamMember.where(user_id: user.id).select(:team_id)).select(:id)
  end

  def capability?(key)
    return false if JrcContactCenter::ModuleAccess.blocked?(account_user, 'service_desk', service_operation(key.to_s))
    return false unless available? && capability_set.allowed?(key)
    if JrcServiceDesk::EmployeeAccess.restricted?(self) && !(administrator? && !employee_portal?)
      return JrcServiceDesk::EmployeeAccess.capabilities(self).include?(key.to_sym)
    end

    true
  end

  def effective_capabilities
    return [] unless available?

    values = capability_set.effective
    values.select { |key| capability?(key) }
  end

  def reporting_allowed?(permission: 'reports_view', unit: nil)
    return false unless capability?(:dashboard_view) && capability?(:tickets_view)

    access = supervision_access
    if unit
      return false unless unit_allowed?(unit)

      !access.restricted?(unit.id) || access.grants(permission).any? { |grant| grant[:unit_id] == unit.id }
    else
      unit_scope.where.not(id: access.restricted_units).exists? || access.any?(permission)
    end
  end

  def supervision_access
    JrcServiceDesk::SupervisionAccess.new(self)
  end

  def managerial_reporting_allowed?(action = :view, unit: nil)
    administrator? && !employee_portal? && capability?("managerial_reports_#{action}") &&
      reporting_allowed?(permission: action == :export ? 'reports_export' : 'reports_view', unit: unit)
  end

  private

  def service_operation(key)
    return 'export' if key.end_with?('_export')
    return 'approve' if key == 'approvals_decide'
    return 'publish' if key == 'customer_publish'
    return 'create' if key.end_with?('_create', '_add', '_request')
    return 'view' if key.include?('_view') || key == 'managerial_reports_indicators'

    'edit'
  end

  def capability_set
    return JrcServiceDesk::Capabilities.new unless available?

    if custom_role_present?
      # Do not accept a foreign/dangling native role or downgrade it to a default role.
      return JrcServiceDesk::Capabilities.new unless account_user.respond_to?(:custom_role)

      role = account_user.custom_role
      return JrcServiceDesk::Capabilities.new unless role && role.persisted? && role.id == account_user.custom_role_id && role.account_id == account.id
      return JrcServiceDesk::Capabilities.new unless account_user.permissions.include?('custom_role')

      JrcServiceDesk::Capabilities.new(custom: true, permissions: role.permissions)
    else
      native = Array(account_user.permissions)
      return JrcServiceDesk::Capabilities.new unless native.include?(account_user.role)

      JrcServiceDesk::Capabilities.new(native_role: account_user.role)
    end
  end

  def refresh_identity(context)
    empty = { account: nil, user: nil, account_user: nil }
    return empty unless context.is_a?(Hash)

    a, u, au = context.values_at(:account, :user, :account_user)
    return empty unless a.is_a?(::Account) && u.is_a?(::User) && au.is_a?(::AccountUser)
    return empty unless a.persisted? && u.persisted? && au.persisted?
    return empty unless au.account_id == a.id && au.user_id == u.id

    fresh_account = ::Account.find_by(id: a.id)
    fresh_user = ::User.find_by(id: u.id)
    fresh_membership = ::AccountUser.find_by(id: au.id, account_id: a.id, user_id: u.id)
    { account: fresh_account, user: fresh_user, account_user: fresh_membership }
  end

  def custom_role_present?
    account_user.respond_to?(:custom_role_id) && !account_user.custom_role_id.nil?
  end
end
