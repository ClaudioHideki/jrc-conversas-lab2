# == Schema Information
#
# Table name: account_users
#
#  id                       :bigint           not null, primary key
#  active_at                :datetime
#  auto_offline             :boolean          default(TRUE), not null
#  availability             :integer          default("online"), not null
#  crm_enabled              :boolean          default(FALSE), not null
#  role                     :integer          default("agent")
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  account_id               :bigint
#  agent_capacity_policy_id :bigint
#  custom_role_id           :bigint
#  inviter_id               :bigint
#  user_id                  :bigint
#
# Indexes
#
#  index_account_users_on_account_id                (account_id)
#  index_account_users_on_agent_capacity_policy_id  (agent_capacity_policy_id)
#  index_account_users_on_custom_role_id            (custom_role_id)
#  index_account_users_on_user_id                   (user_id)
#  uniq_user_id_per_account_id                      (account_id,user_id) UNIQUE
#

class AccountUser < ApplicationRecord
  include AvailabilityStatusable

  belongs_to :account
  belongs_to :user
  belongs_to :inviter, class_name: 'User', optional: true

  enum role: { agent: 0, administrator: 1 }
  enum availability: { online: 0, offline: 1, busy: 2, meeting: 3, feedback: 4, end_shift: 5, training: 6, bathroom_break: 7, lunch_break: 8,
                       manual_call: 9 }

  accepts_nested_attributes_for :account

  after_create_commit :notify_creation, :create_notification_setting
  after_destroy :notify_deletion, :remove_user_from_account
  after_save :update_presence_in_redis, if: :saved_change_to_availability?
  after_update_commit :resume_human_distribution, if: -> { saved_change_to_availability? || saved_change_to_auto_assignment_enabled? }
  after_update :audit_backoffice_operational_access, if: :saved_change_to_backoffice_operational_access?
  after_update :audit_auto_assignment_change, if: :saved_change_to_auto_assignment_enabled?
  after_commit :invalidate_filtered_unread_count_visibility, on: [:create, :destroy]
  after_update_commit :invalidate_filtered_unread_count_visibility_update, if: :filtered_unread_count_visibility_changed?

  validates :user_id, uniqueness: { scope: :account_id }

  def create_notification_setting
    setting = user.notification_settings.new(account_id: account.id)
    setting.selected_email_flags = [:email_conversation_assignment]
    setting.selected_push_flags = [:push_conversation_assignment]
    setting.save!
  end

  def remove_user_from_account
    ::Agents::DestroyJob.perform_later(account, user)
  end

  def permissions
    base_permissions = administrator? ? ['administrator'] : ['agent']
    base_permissions << 'jrc_crm' if account.feature_enabled?('jrc_crm')
    base_permissions
  end

  def push_event_data
    {
      id: id,
      availability: availability,
      auto_assignment_enabled: auto_assignment_enabled?,
      role: role,
      user_id: user_id
    }
  end

  private

  def resume_human_distribution
    return unless online? && auto_assignment_enabled? && JrcHumanAssignment::Policy.enabled?(account)

    JrcHumanAssignment::DispatchJob.perform_later(account_id)
  end

  def audit_backoffice_operational_access
    Audited::Audit.create!(auditable: self, associated: account, user: Current.user, action: 'update',
                           audited_changes: { 'backoffice_operational_access' => saved_change_to_backoffice_operational_access },
                           comment: 'backoffice_operational_access')
  end

  def audit_auto_assignment_change
    Audited::Audit.create!(auditable: self, associated: account, user: Current.user, action: 'update',
                           audited_changes: { 'auto_assignment_enabled' => saved_change_to_auto_assignment_enabled },
                           comment: 'auto_assignment_configuration_v1')
  end

  def notify_creation
    Rails.configuration.dispatcher.dispatch(AGENT_ADDED, Time.zone.now, account: account)
  end

  def notify_deletion
    Rails.configuration.dispatcher.dispatch(AGENT_REMOVED, Time.zone.now, account: account)
  end

  def update_presence_in_redis
    OnlineStatusTracker.set_status(account.id, user.id, availability)
  end

  def filtered_unread_count_visibility_changed?
    previous_changes.key?('role') || previous_changes.key?('custom_role_id')
  end

  def invalidate_filtered_unread_count_visibility
    ::Conversations::UnreadCounts::FilteredCountInvalidator.new(account).user_visibility_changed!(user_id: user_id)
  end

  def invalidate_filtered_unread_count_visibility_update
    dispatch_account_cache_invalidated if invalidate_filtered_unread_count_visibility
  end

  def dispatch_account_cache_invalidated
    Rails.configuration.dispatcher.dispatch(ACCOUNT_CACHE_INVALIDATED, Time.zone.now, account: account, cache_keys: account.cache_keys)
  end
end

AccountUser.prepend_mod_with('AccountUser')
AccountUser.include_mod_with('Audit::AccountUser')
AccountUser.include_mod_with('Concerns::AccountUser')
