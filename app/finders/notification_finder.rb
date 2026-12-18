class NotificationFinder
  prepend JrcContactCenter::EndingNotificationFinder
  attr_reader :current_user, :current_account, :params

  RESULTS_PER_PAGE = 15

  def initialize(current_user, current_account, params = {})
    @current_user = current_user
    @current_account = current_account
    @params = params
    set_up
  end

  def notifications
    @notifications.page(current_page).per(RESULTS_PER_PAGE).order(last_activity_at: sort_order)
  end

  def unread_count
    if type_included?('read')
      # If we're including read notifications, filter to unread
      @notifications.where(read_at: nil).count
    else
      # Already filtered to unread notifications, just count
      @notifications.count
    end
  end

  def count
    @notifications.count
  end

  private

  def set_up
    find_all_notifications
    filter_snoozed_notifications
    filter_read_notifications
  end

  def find_all_notifications
    @notifications = current_user.notifications.where(account_id: @current_account.id)
    visible = Conversations::InboxVisibility.new(account: current_account, user: current_user).restrict(current_account.conversations).select(:id)
    @notifications = @notifications.where.not(primary_actor_type: 'Conversation').or(
      @notifications.where(primary_actor_type: 'Conversation', primary_actor_id: visible)
    )
    relationship = @notifications.where(notification_type: 'relationship_action')
    member = @current_account.account_users.find_by(user_id: current_user.id)
    policy = member && JrcRelationship::ModulePolicy.new({ account: @current_account, user: current_user, account_user: member }, @current_account)
    if policy&.access?
      allowed = JrcRelationship::Context.new(member).records(JrcRelationship::Action).select(:id)
      relationship = relationship.where(primary_actor_id: allowed)
    else
      relationship = relationship.none
    end
    @notifications = @notifications.where.not(notification_type: 'relationship_action').or(relationship)
    clocks = @notifications.where(notification_type: 'service_desk_clock')
    if member
      ctx = JrcServiceDesk::OperationalContext.new(account: current_account, user: current_user, account_user: member)
      ids = if ctx.capability?(:sla_view)
              JrcServiceDesk::TicketPolicy::Scope.new(ctx.to_h,
                                                      JrcServiceDesk::Ticket).resolve_for('sla_view').select(:id)
            else
              JrcServiceDesk::Ticket.none.select(:id)
            end
      clocks = clocks.where(primary_actor_id: ids)
    else
      clocks = clocks.none
    end
    @notifications = @notifications.where.not(notification_type: 'service_desk_clock').or(clocks)
    @notifications = JrcApprovals::Notifications.restrict(@notifications)
  end

  def filter_snoozed_notifications
    @notifications = @notifications.where(snoozed_until: nil) unless type_included?('snoozed')
  end

  def filter_read_notifications
    @notifications = @notifications.where(read_at: nil) unless type_included?('read')
  end

  def type_included?(type)
    (params[:includes] || []).include?(type)
  end

  def current_page
    params[:page] || 1
  end

  def sort_order
    params[:sort_order] || :desc
  end
end
