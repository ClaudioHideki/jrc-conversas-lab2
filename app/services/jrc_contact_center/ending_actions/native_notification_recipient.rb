# frozen_string_literal: true

# Current native target/owner authority only, not activation or delivery.
# The executor must still bind its immutable origin, rule and independent receipt.
# A block keeps target assignment stable while the existing feed receipt is made.
class JrcContactCenter::EndingActions::NativeNotificationRecipient
  def initialize(account:, member:)
    @account = account
    @member_id = member.id
    @user_id = member.user_id
  end

  def call(execution:, &block)
    raise ArgumentError, 'Native recipient block required' unless block

    AccountUser.uncached do
      @account.with_lock('FOR NO KEY UPDATE') do
        raise Pundit::NotAuthorizedError unless @account.active?

        reference = reference!(current_member!, execution)
        target = native_record(reference)
        target.with_lock { with_recipient(target, execution, &block) }
      end
    end
  end

  private

  def current_member!
    member = @account.account_users.find_by!(id: @member_id, user_id: @user_id)
    raise Pundit::NotAuthorizedError unless member.user.reload.active_for_authentication?

    member
  end

  def reference!(member, execution)
    value = JrcContactCenter::EndingActions::DestinationTargetReference.new(member: member).call(execution)
    raise Pundit::NotAuthorizedError unless value

    value
  end

  def native_record(reference)
    # The same native policy has already authorized this exact account/target.
    # Fixed cases only: never infer a class or authority from a posted identifier.
    identifier = reference.fetch(:id)
    case reference.fetch(:kind)
    when 'project_task' then JrcProjects::Task.where(account: @account).find(identifier)
    when 'crm_lead' then @account.jrc_crm_leads.find(identifier)
    when 'crm_activity' then @account.jrc_crm_activities.find(identifier)
    when 'service_desk_ticket' then JrcServiceDesk::Ticket.where(account: @account).find(identifier)
    else raise JrcContactCenter::OperationError, 'ending_notification_target_unavailable'
    end
  end

  def with_recipient(target, execution)
    # Reauthorize after acquiring/reloading the target; a move between units or
    # private projects must not reuse the earlier lookup authorization.
    reference = reference!(current_member!, execution)
    user_id = native_owner(target)
    raise JrcContactCenter::OperationError, 'ending_notification_recipient_unassigned' unless user_id

    member = @account.account_users.find_by!(user_id: user_id)
    raise Pundit::NotAuthorizedError unless member.user.reload.active_for_authentication?
    raise Pundit::NotAuthorizedError unless reference!(member, execution) == reference

    yield member, target, reference
  end

  def native_owner(target)
    case target
    when JrcProjects::Task then target.assignee_id
    when JrcCrm::Lead then target.owner_id
    when JrcCrm::Activity then target.user_id
    when JrcServiceDesk::Ticket
      assignment_id = target.assignee_account_user_id
      @account.account_users.find(assignment_id).user_id if assignment_id
    else raise JrcContactCenter::OperationError, 'ending_notification_target_unavailable'
    end
  end
end
