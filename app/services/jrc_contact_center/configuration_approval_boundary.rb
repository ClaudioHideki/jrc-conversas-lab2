# frozen_string_literal: true

# Account/source authority precedes the Central's Request row/advisory locks.
# Only the two new origins enter this boundary; every prior origin keeps its path.
class JrcContactCenter::ConfigurationApprovalBoundary
  def self.with_key(account:, user:, key:)
    return yield unless JrcContactCenter::ConfigurationApprovalCatalog.include?(key)

    member = account.account_users.find_by!(user_id: user&.id)
    JrcContactCenter::AuthorityTransaction.call(account: account, member: member) { yield }
  end

  def self.with_request(account:, user:, request_id:)
    values = JrcApprovals::Request.where(account_id: account.id, id: request_id).pick(:module_key, :event_key)
    key = values&.join('.')
    with_key(account: account, user: user, key: key) { yield }
  end
end
