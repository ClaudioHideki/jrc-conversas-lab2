# Normalize only Call Center authorities after the native/Enterprise permission chain.
module JrcContactCenter::AccountUserPermissions
  DESK_NAVIGATION = 'jrc_control_desk_navigation'.freeze

  def permissions
    native_permissions = super - JrcContactCenter::ModulePolicy::PERMISSIONS - [DESK_NAVIGATION]
    native_permissions -= ['jrc_crm'] if JrcContactCenter::ModuleAccess.blocked?(self, 'crm')
    native_permissions -= ['report_manage'] if JrcContactCenter::ModuleAccess.blocked?(self, 'reports')
    return native_permissions unless account.feature_enabled?('jrc_contact_center')

    context = { account: account, account_user: self, user: user }
    policy = JrcContactCenter::ModulePolicy.new(context, :contact_center)
    effective = policy.effective_permissions
    # Route marker only. It cannot be assigned through the grant catalog.
    return native_permissions + [DESK_NAVIGATION] if effective.empty? && policy.desk_navigation?

    native_permissions + effective
  end
end
