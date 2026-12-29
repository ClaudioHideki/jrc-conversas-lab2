class Api::V1::Accounts::Conversations::MessagesController < Api::V1::Accounts::Conversations::BaseController
  before_action :ensure_api_inbox, only: :update

  def index
    @messages = message_finder.perform
  end

  def create
    user = Current.user || @resource
    mb = Messages::MessageBuilder.new(user, @conversation, params)
    @message = mb.perform { |message| message.jrc_meta_token_id = @access_token&.id }
  rescue StandardError => e
    render_could_not_create_error(e.message)
  end

  def update
    if JrcBroker::MetaApiInbox.selected?(@conversation.inbox) && !broker_token?
      return head :forbidden
    end

    if params.key?(:broker_delivery)
      check_admin_authorization?
      proof = params[:broker_delivery]
      proof = proof.to_unsafe_h if proof.is_a?(ActionController::Parameters)
      JrcBroker::OutboundReceipt.new(message, status: permitted_params[:status], proof: proof,
                                              external_error: permitted_params[:external_error]).perform
    else
      Messages::StatusUpdateService.new(message, permitted_params[:status], permitted_params[:external_error]).perform
    end
    @message = message
  rescue JrcBroker::OutboundReceipt::Error => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def destroy
    JrcBroker::HistoryRetention.guard(message) do
      message.update!(content: I18n.t('conversations.messages.deleted'), content_type: :text, content_attributes: { deleted: true })
      message.attachments.destroy_all
    end
  end

  def retry
    return if message.blank?
    if JrcBroker::MetaApiInbox.selected?(message.inbox) || message.content_attributes['jrc_meta_delivery_version'] == 1 ||
       JrcBrokerWebhookObligation.exists?(message_id: message.id) || JrcBroker::ProjectionReceipt.current(message, message.content_attributes.to_h)
      return render json: { error: 'JRC_BROKER_RETRY_REQUIRES_RECONCILIATION' }, status: :conflict
    end

    return render_whatsapp_retry if @conversation.inbox.channel_type == 'Channel::Whatsapp' &&
                                           @conversation.inbox.channel.provider == 'whatsapp_cloud'

    return head :unprocessable_entity if message.incoming?
    return retry_generic_message unless Messages::DirectWaidRetryGuard.configured?(message.inbox)

    message.with_lock do
      if Messages::DirectWaidRetryGuard.applies?(message)
        render json: { error: 'JRC_DIRECT_WAID_RETRY_REQUIRES_RECONCILIATION' }, status: :conflict
      elsif JrcBroker::ProjectionReceipt.current(message, message.content_attributes.to_h)
        render json: { error: 'JRC_BROKER_RETRY_REQUIRES_RECONCILIATION' }, status: :conflict
      else
        retry_generic_message
      end
    end
  rescue StandardError => e
    render_could_not_create_error(e.message)
  end

  def translate
    return head :ok if already_translated_content_available?

    translated_content = Integrations::GoogleTranslate::ProcessorService.new(
      message: message,
      target_language: permitted_params[:target_language]
    ).perform

    if translated_content.present?
      translations = {}
      translations[permitted_params[:target_language]] = translated_content
      translations = message.translations.merge!(translations) if message.translations.present?
      message.update!(translations: translations)
    end

    render json: { content: translated_content }
  rescue Google::Cloud::Error => e
    # `details` carries the clean human message; `message` includes gRPC debug noise
    render_could_not_create_error(e.details.presence || e.message)
  end

  private

  def broker_token?
    @access_token && ENV['JRC_META_API_INGRESS_TOKEN_ID'] == @access_token.id.to_s
  end

  def retry_generic_message
    Messages::StatusUpdateService.new(message, 'sent').perform
    message.update!(content_attributes: {})
    ::SendReplyJob.perform_later(message.id)
  end

  def render_whatsapp_retry
    result = Messages::WhatsappRetryService.new(message: message, actor: Current.user).perform
    if result[:status] == 'blocked'
      render json: { error: I18n.t("errors.whatsapp.retry.#{result[:reason]}"), retry: result }, status: :unprocessable_entity
    else
      child = @conversation.messages.find(result[:message_id])
      render json: message.push_event_data.merge(retry: result, new_message: child.push_event_data), status: :accepted
    end
  end

  def message
    @message ||= @conversation.messages.find(permitted_params[:id])
  end

  def message_finder
    @message_finder ||= MessageFinder.new(@conversation, params)
  end

  def conversation_permission
    action_name == 'index' ? :read? : super
  end

  def permitted_params
    params.permit(:id, :target_language, :status, :external_error)
  end

  def already_translated_content_available?
    message.translations.present? && message.translations[permitted_params[:target_language]].present?
  end

  # API inbox check
  def ensure_api_inbox
    # Only API inboxes can update messages
    render json: { error: 'Message status update is only allowed for API inboxes' }, status: :forbidden unless @conversation.inbox.api?
  end
end
