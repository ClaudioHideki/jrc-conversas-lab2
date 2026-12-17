class Conversations::PermissionFilterService
  attr_reader :conversations, :user, :account

  def initialize(conversations, user, account)
    @conversations = conversations
    @user = user
    @account = account
  end

  def perform
    restrict_inbox_visibility(user_role == 'administrator' ? conversations : accessible_conversations)
  end

  def for_read
    scope = perform
    visibility = Conversations::InboxVisibility.new(account: account, user: user)
    ids = visibility.broker_member_inbox_ids
    ids.empty? ? scope : scope.where.not(conversations: { inbox_id: ids }).or(visibility.broker_member_read_scope(conversations, ids))
  end

  private

  def restrict_inbox_visibility(scope)
    Conversations::InboxVisibility.new(account: account, user: user).restrict(scope)
  end

  def accessible_conversations
    conversations.where(inbox: user.inboxes.where(account_id: account.id))
  end

  def account_user
    AccountUser.find_by(account_id: account.id, user_id: user.id)
  end

  def user_role
    account_user&.role
  end
end

Conversations::PermissionFilterService.prepend_mod_with('Conversations::PermissionFilterService')
