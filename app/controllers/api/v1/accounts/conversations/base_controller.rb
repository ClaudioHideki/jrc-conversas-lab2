class Api::V1::Accounts::Conversations::BaseController < Api::V1::Accounts::BaseController
  before_action :conversation

  private

  def conversation
    @conversation ||= Current.account.conversations.find_by!(display_id: params[:conversation_id])
    authorize @conversation, conversation_permission
    head :forbidden if !request.get? && !request.head? && @conversation.broker_standby?
    @conversation
  end

  def conversation_permission
    :show?
  end
end
