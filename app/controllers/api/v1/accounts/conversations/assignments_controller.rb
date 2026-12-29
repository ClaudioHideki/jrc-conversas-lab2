class Api::V1::Accounts::Conversations::AssignmentsController < Api::V1::Accounts::Conversations::BaseController
  # assigns agent/team to a conversation
  def create
    if params.key?(:assignee_id) || agent_bot_assignment?
      set_agent
    elsif params.key?(:team_id)
      set_team
    else
      render json: nil
    end
  end

  private

  def set_agent
    if !agent_bot_assignment? && JrcBroker::MetaApiInbox.self_assignment?(@conversation, Current.user&.id, params[:assignee_id], authenticate_by_access_token?)
      return accept_team_conversation
    end

    render_agent(assign_agent)
  end

  def assign_agent
    Conversations::AssignmentService.new(
      conversation: @conversation,
      assignee_id: params[:assignee_id],
      assignee_type: params[:assignee_type]
    ).perform
  end

  def accept_team_conversation
    actor_id = Current.user.id
    binding = JrcBroker::MetaApiInbox.current_binding(@conversation.inbox)
    raise Pundit::NotAuthorizedError unless binding

    resource = @conversation.with_lock do
      raise Pundit::NotAuthorizedError unless JrcBroker::MetaApiInbox.eligible?(@conversation, actor_id)
      raise Pundit::NotAuthorizedError if @conversation.assignee_id && @conversation.assignee_id != actor_id

      assign_agent
    end
    JrcBroker::HumanAcceptanceJob.perform_later(@conversation.account_id, @conversation.inbox_id, @conversation.id,
                                               @conversation.team_id, actor_id, Time.current.utc.iso8601(6), SecureRandom.uuid,
                                               binding.fetch(:binding_digest))
    render_agent(resource)
  end

  def render_agent(resource)
    case resource
    when User
      render partial: 'api/v1/models/agent', formats: [:json], locals: { resource: resource }
    when AgentBot
      render partial: 'api/v1/models/agent_bot_slim', formats: [:json], locals: { resource: resource }
    else
      render json: nil
    end
  end

  def set_team
    @team = Current.account.teams.find_by(id: params[:team_id])
    @conversation.update!(team: @team)
    render json: @team
  end

  def agent_bot_assignment?
    params[:assignee_type].to_s == 'AgentBot'
  end
end
