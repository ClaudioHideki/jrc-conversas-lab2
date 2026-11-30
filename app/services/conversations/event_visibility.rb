class Conversations::EventVisibility
  def self.tokens(conversation)
    account = conversation.account
    tokens = (conversation.inbox.members.pluck(:pubsub_token) + account.administrators.pluck(:pubsub_token)).uniq
    filter_tokens(account: account, conversation: conversation, tokens: tokens)
  end

  def self.filter_tokens(account:, conversation:, tokens:, previously_bound: false)
    new(account: account, conversation: conversation, tokens: tokens).filter(previously_bound: previously_bound)
  end

  def self.broker_conversation(account, event_name, payload)
    lookup = reference(event_name, payload)
    return unless lookup

    account.conversations.where(inbox_id: JrcBrokerInboxBinding.enabled_for_account(account).select(:inbox_id)).find_by(lookup)
  end

  def self.reference(event_name, data)
    return { display_id: data[:conversation_id] } if event_name.start_with?('message.') || event_name == 'first.reply.created'
    return { display_id: data[:conversation][:id] } if data[:conversation].is_a?(Hash)
    return notification_reference(data) if %w[notification.created notification.updated].include?(event_name)
    return unless data[:id] && (event_name.start_with?('conversation.') || %w[assignee.changed team.changed].include?(event_name))

    { display_id: data[:id] }
  end

  def self.notification_reference(data)
    item = data[:notification]
    { id: item[:primary_actor_id] } if item&.dig(:primary_actor_type) == 'Conversation'
  end
  private_class_method :notification_reference

  def initialize(account:, conversation:, tokens:)
    @account = account
    @conversation = conversation
    @tokens = tokens
    @policy = JrcHumanAssignment::Policy.connection_for(account, conversation.inbox_id)
  end

  def filter(previously_bound: false, grant_broker_reads: true)
    @bound = grant_broker_reads && JrcBrokerInboxBinding.enabled_for_account(@account).exists?(inbox_id: @conversation.inbox_id)
    @exclusive = @policy&.fetch('visibility', nil) == 'assigned_only'
    return @tokens unless @exclusive || @bound || previously_bound

    @users = User.where(pubsub_token: @tokens).index_by(&:pubsub_token)
    @members = @account.account_users.where(user_id: @users.values.map(&:id)).index_by(&:user_id)
    @inbox_members = @bound ? @conversation.inbox.inbox_members.where(user_id: @members.keys).pluck(:user_id).to_set : Set.new
    @history_current = Conversations::InboxVisibility.current_broker_history?(@conversation) if @bound
    @candidates = [@conversation.assignee_id] + Array(@policy&.fetch('supervisor_ids', nil))
    @tokens.select { |token| allowed_token?(token) }
  end

  private

  def allowed_token?(token)
    user = @users[token]
    return customer_tokens.include?(token) unless user

    member = @members[user.id]
    return false unless member
    return @history_current if @inbox_members.include?(user.id)
    return false if @exclusive && !(@candidates.include?(user.id) || administrator?(member))

    ConversationPolicy.new({ account: @account, user: user, account_user: member }, @conversation).show?
  end

  def administrator?(member)
    member.administrator? && member.custom_role_id.nil?
  end

  def customer_tokens
    @customer_tokens ||= @conversation.contact.contact_inboxes.where(inbox_id: @account.inboxes.select(:id)).pluck(:pubsub_token)
  end
end
