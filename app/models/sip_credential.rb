# == Schema Information
#
# Table name: sip_credentials
#
#  id                     :bigint           not null, primary key
#  call_history_extension :string
#  enabled                :boolean          default(TRUE), not null
#  extension              :string           not null
#  password               :text             not null
#  sip_domain             :string           not null
#  username               :string           not null
#  wss_server             :string           not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  account_id             :bigint           not null
#  user_id                :bigint           not null
#
# Indexes
#
#  index_sip_credentials_on_account_id              (account_id)
#  index_sip_credentials_on_account_id_and_user_id  (account_id,user_id) UNIQUE
#  index_sip_credentials_on_user_id                 (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#  fk_rails_...  (user_id => users.id)
#
class SipCredential < ApplicationRecord
  belongs_to :account
  belongs_to :user

  encrypts :password

  validates :wss_server, :sip_domain, :extension, :username, :password, presence: true
  validates :user_id, uniqueness: { scope: :account_id }
  validate :user_belongs_to_account
  validate :secure_websocket_server
  validate :exclusive_history_extension, if: :history_enabled?
  before_validation :reset_history_start_on_extension_change

  def configured?
    enabled? && [wss_server, sip_domain, extension, username, password].all?(&:present?)
  end

  # `username` is the SIP authentication identity kept for compatibility with
  # existing records and clients. The PBX CDR lookup must never use it.
  alias_attribute :sip_username, :username

  def history_extension
    call_history_extension.presence || extension
  end

  def history_enabled?
    history_authorized_at.present?
  end

  def history_enabled=(value)
    self.history_authorized_at = ActiveModel::Type::Boolean.new.cast(value) ? (history_authorized_at || Time.current) : nil
  end

  def history_available?(integration)
    return false unless history_enabled? && integration

    membership = account.account_users.find_by(user_id: user_id)
    return false unless membership && membership.created_at <= history_authorized_at
    return false if competing_history_extensions.exists?

    scope = integration.history_scope_key
    scope.present? && !shared_provider_extension?(scope)
  end

  private

  def reset_history_start_on_extension_change
    return unless history_enabled? && persisted?

    previous = call_history_extension_in_database.presence || extension_in_database
    self.history_authorized_at = Time.current if previous != history_extension
  end

  def exclusive_history_extension
    unless /\A[0-9]{1,20}\z/.match?(history_extension.to_s)
      errors.add(:call_history_extension, :invalid)
      return
    end

    scope = account.telephony_integration&.history_scope_key
    return unless competing_history_extensions.exists? || (scope && shared_provider_extension?(scope))

    errors.add(:call_history_extension, :taken)
  end

  def competing_history_extensions
    account.sip_credentials.where.not(id: id)
           .where("extension = :ramal OR COALESCE(NULLIF(call_history_extension, ''), extension) = :ramal", ramal: history_extension)
  end

  def shared_provider_extension?(scope)
    accounts = SipCredential.where.not(account_id: account_id)
                            .where("COALESCE(NULLIF(call_history_extension, ''), extension) = ?", history_extension)
                            .where.not(history_authorized_at: nil).select(:account_id)
    TelephonyIntegration.where(account_id: accounts).find_each.any? { |integration| integration.history_scope_key == scope }
  end

  def user_belongs_to_account
    return if account&.users&.exists?(id: user_id)

    errors.add(:user, 'não pertence à conta')
  end

  def secure_websocket_server
    return if wss_server.blank? || wss_server.start_with?('wss://')

    errors.add(:wss_server, 'deve usar wss://')
  end
end
