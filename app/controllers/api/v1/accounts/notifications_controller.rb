class Api::V1::Accounts::NotificationsController < Api::V1::Accounts::BaseController
  prepend JrcContactCenter::EndingNotificationController
  RESULTS_PER_PAGE = 15
  include DateRangeHelper

  before_action :fetch_notification, only: [:update, :destroy, :snooze, :unread]
  before_action :set_primary_actor, only: [:read_all]
  before_action :set_current_page, only: [:index]

  def index
    @notifications = notification_finder.notifications
    @unread_count = notification_finder.unread_count
    @count = notification_finder.count
  end

  def read_all
    # rubocop:disable Rails/SkipsModelValidations
    if @primary_actor
      current_user.notifications.where(account_id: current_account.id, primary_actor: @primary_actor, read_at: nil)
                  .update_all(read_at: DateTime.now.utc)
    else
      relation = current_user.notifications.where(account_id: current_account.id, read_at: nil)
      JrcContactCenter::EndingActions::NativeNotifications.restrict(relation).update_all(read_at: DateTime.now.utc)
    end
    # rubocop:enable Rails/SkipsModelValidations
    head :ok
  end

  def update
    @notification.update(read_at: DateTime.now.utc)
    render json: notification_payload
  end

  def unread
    @notification.update(read_at: nil)
    render json: notification_payload
  end

  def destroy
    @notification.destroy
    head :ok
  end

  def destroy_all
    if params[:type] == 'read'
      ::Notification::DeleteNotificationJob.perform_later(Current.user, Current.account, type: :read)
    else
      ::Notification::DeleteNotificationJob.perform_later(Current.user, Current.account, type: :all)
    end
    head :ok
  end

  def unread_count
    @unread_count = notification_finder.unread_count
    render json: @unread_count
  end

  def snooze
    updated_meta = (@notification.meta || {}).merge('last_snoozed_at' => nil)
    @notification.update(snoozed_until: parse_date_time(params[:snoozed_until].to_s), meta: updated_meta) if params[:snoozed_until]
    render json: notification_payload
  end

  private

  def set_primary_actor
    return unless params[:primary_actor_type]
    return unless Notification::PRIMARY_ACTORS.include?(params[:primary_actor_type])

    if JrcApprovals::Notifications::ACTORS.include?(params[:primary_actor_type])
      @primary_actor = JrcApprovals::Notifications.actor!(account: Current.account, user: Current.user,
                                                                type: params[:primary_actor_type], id: params[:primary_actor_id])
    elsif params[:primary_actor_type] == 'JrcServiceDesk::Ticket'
      ctx = JrcServiceDesk::OperationalContext.new(pundit_user)
      raise ActiveRecord::RecordNotFound unless ctx.capability?(:sla_view)

      @primary_actor = JrcServiceDesk::TicketPolicy::Scope.new(ctx.to_h, JrcServiceDesk::Ticket).resolve_for('sla_view').find(params[:primary_actor_id])
    elsif params[:primary_actor_type] == 'JrcRelationship::Action'
      @primary_actor = JrcRelationship::Context.new(Current.account_user).records(JrcRelationship::Action).find(params[:primary_actor_id])
    else
      @primary_actor = params[:primary_actor_type].safe_constantize.find_by(id: params[:primary_actor_id])
    end
  end

  def fetch_notification
    @notification = current_user.notifications.where(account_id: Current.account.id).find(params[:id])
    raise ActiveRecord::RecordNotFound if @notification.service_desk_clock? && !JrcServiceDesk::ClockAlerts.visible?(@notification)
    raise ActiveRecord::RecordNotFound if @notification.relationship_action? && !JrcRelationship::Notifications.visible?(@notification)
    raise ActiveRecord::RecordNotFound if @notification.approval_event? && !JrcApprovals::Notifications.visible?(@notification)
  end

  def notification_payload
    @notification.approval_event? ? @notification.push_event_data : @notification
  end

  def set_current_page
    @current_page = params[:page] || 1
  end

  def notification_finder
    @notification_finder ||= NotificationFinder.new(Current.user, Current.account, params)
  end
end
