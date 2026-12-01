class Api::V1::Accounts::Conversations::LegacyHistoriesController < Api::V1::Accounts::Conversations::BaseController
  def show
    response.headers['Cache-Control'] = 'private, no-store'
    messages, next_cursor = timeline.page(before: params[:before])
    render json: { payload: messages, meta: { next_cursor: next_cursor } }
  rescue JrcBroker::LegacyTimeline::InvalidCursor
    render json: { error: 'LEGACY_HISTORY_INVALID_CURSOR' }, status: :bad_request
  end

  def attachment
    response.headers['Cache-Control'] = 'private, no-store'
    file = timeline.attachment(params[:attachment_id])
    return head :not_found unless file

    blob = file.blob
    response.headers['Content-Type'] = blob.content_type_for_serving
    response.headers['Content-Disposition'] = ActionDispatch::Http::ContentDisposition.format(disposition: 'attachment', filename: blob.filename.to_s)
    response.headers['Content-Length'] = blob.byte_size.to_s
    response.headers['X-Content-Type-Options'] = 'nosniff'
    response.headers['Content-Security-Policy'] = "sandbox; default-src 'none'"
    self.response_body = Enumerator.new { |stream| blob.download { |chunk| stream << chunk } }
  end

  private

  def timeline
    JrcBroker::LegacyTimeline.new(conversation: @conversation, user: Current.user)
  end

  def conversation_permission
    :read?
  end
end
