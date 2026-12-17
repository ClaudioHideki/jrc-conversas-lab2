class JrcBrokerInboxBinding < ApplicationRecord
  belongs_to :account
  belongs_to :inbox, touch: true
  has_many :grants, class_name: 'JrcBrokerInboxGrant', foreign_key: :inbox_id, primary_key: :inbox_id, dependent: :destroy, inverse_of: :binding

  validates :inbox_id, uniqueness: true
  validates :integration_id, :instance_id, presence: true
  validates :integration_id, uniqueness: { scope: :account_id }
  validate :inbox_belongs_to_account
  after_commit :reset_member_reads, if: :read_scope_changed?

  def self.enabled_for_account(account)
    return none unless JrcBroker::Configuration.enabled? && account.feature_enabled?('jrc_broker')

    where(account_id: JrcBrokerIntegration.where(account_id: account.id).select(:account_id),
          inbox_id: account.inboxes.where(channel_type: 'Channel::Api').select(:id))
  end

  def self.reset_member_reads(account, inbox_ids)
    ids = account.inboxes.where(id: inbox_ids).select(:id)
    members = account.users.joins(:inbox_members).where(inbox_members: { inbox_id: ids }).distinct.pluck(:id, :pubsub_token)
    return if members.empty?

    Conversations::UnreadCounts::FilteredCountInvalidator.new(account).users_visibility_changed!(user_ids: members.map(&:first))
    ActionCableBroadcastJob.perform_later(members.map(&:last), 'conversation.access_reset', { account_id: account.id })
  end

  private

  def read_scope_changed?
    destroyed? || previous_changes.keys.intersect?(%w[id account_id inbox_id instance_id integration_id])
  end

  def reset_member_reads
    self.class.reset_member_reads(account, [inbox_id, inbox_id_before_last_save].compact.uniq) if account
    if saved_change_to_account_id? && account_id_before_last_save && (previous = Account.find_by(id: account_id_before_last_save))
      self.class.reset_member_reads(previous, [inbox_id_before_last_save || inbox_id])
    end
  end

  def inbox_belongs_to_account
    errors.add(:inbox, 'must be an API inbox in this account') unless inbox&.account_id == account_id && inbox&.channel_type == 'Channel::Api'
  end
end
