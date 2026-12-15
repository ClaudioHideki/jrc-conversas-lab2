# frozen_string_literal: true

# Preparation records only an authenticated local audit; no provider commands.
class Api::V1::Accounts::JrcContactCenter::ConfigurationReviewsController < Api::V1::Accounts::JrcContactCenter::ConfigurationAuditsController
  before_action -> { authorize_contact_center!(:configure?) }

  def show
    render json: base_payload.merge(item: review_service.preview)
  end

  def create
    result = review_service.create(review_input)
    render json: base_payload.merge(item: result), status: result.fetch('replayed') ? :ok : :created
  end

  private

  def review_service
    JrcContactCenter::ConfigurationReview.new(
      account: Current.account, member: Current.account_user, audit_id: params[:configuration_audit_id]
    )
  end

  def review_input
    raw = request.raw_post
    invalid_review! unless request.media_type == 'application/json' && raw.bytesize <= 16_384
    body = JSON.parse(raw)
    invalid_review! unless body.is_a?(Hash) && body.keys == ['configuration_review']

    body.fetch('configuration_review')
  rescue JSON::ParserError, Encoding::CompatibilityError
    invalid_review!
  end

  def invalid_review!
    raise JrcContactCenter::OperationError, 'invalid_configuration_review'
  end
end
