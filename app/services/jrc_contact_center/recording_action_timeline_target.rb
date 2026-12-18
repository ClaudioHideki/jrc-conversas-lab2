# frozen_string_literal: true

# Resolve status, owner and deadline from the currently authorized native record.
# No historical audit payload supplies a current state or destination authority.
class JrcContactCenter::RecordingActionTimelineTarget
  def initialize(account:, member:)
    @account = account
    @member = member
    @context = { account: account, account_user: member, user: member.user }
  end

  def call(target)
    return hidden unless target

    current = case target.fetch(:kind)
              when 'project_task' then project_task(target)
              when 'service_desk_ticket' then ticket(target)
              when 'crm_activity', 'crm_lead' then crm(target)
              when 'relationship_action' then relationship(target)
              else return hidden
              end
    { target: target, current: current }
  rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError
    hidden
  end

  private

  def hidden
    { target: nil, current: nil }
  end

  def owner(id)
    user = @account.users.find_by(id: id)
    user && { id: user.id.to_s, name: user.name }
  end

  def fields(title:, status:, assignee:, due_at: nil, due_on: nil)
    { title: title, status: status, assignee: assignee, due_at: due_at&.iso8601(6), due_on: due_on&.iso8601 }
  end

  def project_task(target)
    project = JrcOperations::Access.projects(@member).find(target.fetch(:project_id))
    unless JrcProjects::Authorization.allowed?(account_user: @member, capability: 'projects.task.view', project: project)
      raise Pundit::NotAuthorizedError
    end

    task = JrcProjects::Task.where(account: @account, project: project).find(target.fetch(:id))
    fields(title: task.title, status: task.status, assignee: owner(task.assignee_id), due_on: task.due_on)
  end

  def ticket(target)
    record = JrcServiceDesk::TicketPolicy::Scope.new(@context, JrcServiceDesk::Ticket).resolve.find(target.fetch(:id))
    data = JrcServiceDesk::Presenter.new(user_context: @context, read_only: true).ticket(record)
    # SLA is included by the native presenter only with its separate permission.
    { title: data.fetch(:title), status: data.dig(:status, :name), assignee: data[:assignee],
      due_at: data.dig(:sla, :resolution_due_at), due_on: nil }
  end

  def crm(target)
    rows = target.fetch(:kind) == 'crm_activity' ? @account.jrc_crm_activities : @account.jrc_crm_leads
    record = JrcDomainCommands::ResourceScope.new(account: @account, user: @member.user).authorize!(rows.find(target.fetch(:id)))
    return fields(title: record.name, status: record.status, assignee: owner(record.owner_id)) if target.fetch(:kind) == 'crm_lead'

    fields(title: record.title, status: record.status, assignee: owner(record.user_id), due_at: record.due_at)
  end

  def relationship(target)
    context = JrcRelationship::Context.new(@member)
    record = context.records(JrcRelationship::Action).find(target.fetch(:id))
    fields(title: record.reason, status: record.status, assignee: owner(record.owner_id), due_at: record.due_at)
  end
end
