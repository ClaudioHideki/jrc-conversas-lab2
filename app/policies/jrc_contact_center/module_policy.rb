# frozen_string_literal: true

class JrcContactCenter::ModulePolicy < ApplicationPolicy
  PERMISSIONS = %w[
    jrc_contact_center_view
    jrc_contact_center_operate
    jrc_contact_center_supervise
    jrc_contact_center_configure
    jrc_contact_center_reports
    jrc_contact_center_administer
    jrc_contact_center_monitor
    jrc_contact_center_recordings_view
    jrc_contact_center_recordings_listen
    jrc_contact_center_recordings_download
    jrc_contact_center_recordings_share
    jrc_contact_center_publish
    jrc_contact_center_approve
    jrc_contact_center_audit
    jrc_contact_center_quality_review
  ].freeze

  def access?
    return false if JrcContactCenter::ModuleAccess.blocked?(account_user, 'call_center')

    valid_context? && account.active? && account.feature_enabled?('jrc_contact_center') &&
      sources.eligible? && allowed?('view', native: native_role?)
  end

  # Desk access does not grant operational or delegation authority.
  def desk_navigation?
    return false unless valid_context? && account.id == 1 && account_user.administrator?
    return false unless account.active? && account.feature_enabled?('jrc_contact_center') && user.active_for_authentication?

    grant = sources.individual
    (grant.nil? || grant.eligible?) && !sources.denied?('jrc_contact_center_view')
  end

  def desk_read?(permission)
    desk_navigation? && !sources.denied?("jrc_contact_center_#{permission}")
  end

  def desk_index?
    access? || desk_navigation?
  end

  def operate?
    access? && allowed?('operate', native: native_role?)
  end

  def supervise?
    access? && allowed?('supervise', native: administrator?)
  end

  def configure?
    access? && !sources.denied?('jrc_contact_center_configure') &&
      (allowed?('configure', native: administrator?) || allowed?('administer'))
  end

  def control?
    supervise? || configure?
  end

  def reports?
    access? && !sources.denied?('jrc_contact_center_reports') &&
      (allowed?('reports', native: administrator?) || allowed?('supervise'))
  end

  # These are new authorities, not aliases for administrator/configure/report.
  %w[administer monitor publish approve audit].each do |action|
    define_method("#{action}?") do
      access? && allowed?(action) && !JrcContactCenter::ModuleAccess.blocked?(account_user, 'call_center', action)
    end
  end

  def recordings_view?
    access? && allowed?('recordings_view')
  end

  def recordings_listen?
    recordings_view? && allowed?('recordings_listen')
  end

  def recordings_download?
    recordings_view? && allowed?('recordings_download')
  end

  def recordings_share?
    recordings_view? && allowed?('recordings_share')
  end

  # Review is independent and never inherits an administrator/configure fallback.
  def quality_review?
    recordings_listen? && allowed?('quality_review')
  end

  def effective_permissions
    return [] unless access?

    PERMISSIONS.select do |permission|
      action = permission.delete_prefix('jrc_contact_center_')
      public_send("#{action == 'view' ? 'access' : action}?")
    end
  end

  private

  def valid_context?
    account.present? && account_user.present? && account_user.account_id == account.id && account_user.user_id == user&.id
  end

  def native_role?
    account_user.custom_role_id.nil?
  end

  def administrator?
    account_user.administrator? && account_user.custom_role_id.nil?
  end

  def allowed?(action, native: false)
    key = "jrc_contact_center_#{action}"
    !sources.denied?(key) && (native || sources.granted?(key))
  end

  def sources
    options = { account: account, member: account_user }
    options[:individual] = user_context[:cc_access_preview] if user_context.key?(:cc_access_preview)
    options[:team_overrides] = user_context[:cc_team_access_preview] if user_context.key?(:cc_team_access_preview)
    options[:extra_permissions] = user_context[:cc_extra_team_permissions] if user_context.key?(:cc_extra_team_permissions)
    options[:team_activity_overrides] = user_context[:cc_team_activity_preview] if user_context.key?(:cc_team_activity_preview)
    @sources ||= JrcContactCenter::PermissionSources.new(**options)
  end
end
