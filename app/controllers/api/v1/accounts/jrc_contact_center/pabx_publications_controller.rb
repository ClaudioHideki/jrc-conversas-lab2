# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::PabxPublicationsController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :prepare_publisher
  rescue_from Pabx::Error, with: :unavailable

  def options
    unit_id = identifier(:unit_id) if params.key?(:unit_id)
    render json: base_payload.merge(@publisher.options(unit_id: unit_id, display_did: params[:display_did] == '1'))
  end

  def access
    raise ActionController::BadRequest unless [true, false].include?(params[:enabled]) && params[:confirm] == true

    result = @publisher.set_access(identifier(:credential_id), params.require(:revision), params[:enabled])
    render json: base_payload.merge(result)
  end

  def review
    render json: base_payload.merge(@publisher.submit(unit_id: identifier(:unit_id), input: attributes))
  end

  def publish
    raise ActionController::BadRequest unless params[:confirm] == true && params[:revision].is_a?(String) && params[:expires].is_a?(Integer)

    confirmation = { revision: params[:revision], expires: params[:expires] }
    result = @publisher.submit(unit_id: identifier(:unit_id), input: attributes, confirmation: confirmation)
    render json: base_payload.merge(result)
  end

  def check
    result = @publisher.reconcile(unit_id: identifier(:unit_id), publication_id: identifier(:publication_id))
    render json: base_payload.merge(result)
  end

  private

  def prepare_publisher
    response.headers['Cache-Control'] = 'no-store'
    authorize_contact_center!(:publish?)
    @publisher = JrcContactCenter::PabxPublisher.new(context: pundit_user, resource: params[:resource])
  end

  def identifier(key)
    text = params.require(key).to_s
    raise ActionController::BadRequest unless text.match?(/\A[1-9]\d{0,17}\z/)

    text.to_i
  end

  def attributes
    form = params.require(:draft)
    raise ActionController::BadRequest unless form.is_a?(ActionController::Parameters) && form.to_s.bytesize <= 16_384

    safe = form.permit(:remove, :confirm_id, :catalog_revision, :credential_id, :credential_revision, :source, :name, :trunk, :extension, :area,
                       :forwarding, :forward_target, :forward_after, :category, :gravacao, :identify, :pinCode, :expediente, :hubId, :exactStatus, :movidesk_status, :movidesk_queue,
                       :bloqfixo, :bloqcel, :bloqinterno, :bloqintl, :destination, :target,
                       :record, :strategy, :wait, :position, :music, :busy, :audio, :timeout, :repeat, :ddr, :kind, :asset,
                       :start, :end, :start_saturday, :end_saturday, :start_sunday, :end_sunday,
                       forward_when: [], members: [], days: [], routes: %i[key type target])
    raise ActionController::BadRequest unless safe.keys.sort == form.keys.sort && safe[:source].to_s != '0'

    if safe.key?(:confirm_id) || safe.key?(:catalog_revision)
      valid = %w[ivr numbers].include?(params[:resource]) && safe[:remove] == true &&
              safe.keys.sort == %w[catalog_revision confirm_id remove source]
      raise ActionController::BadRequest unless valid
    elsif safe.key?(:remove) || safe.key?(:credential_id) || safe.key?(:credential_revision)
      valid = params[:resource] == 'extensions' && safe[:remove] == true &&
              safe.keys.sort == %w[credential_id credential_revision extension remove source]
      raise ActionController::BadRequest unless valid
    end
    safe.to_h.deep_stringify_keys
  end

  def unavailable
    render json: base_payload.merge(state: 'unavailable'), status: :bad_gateway
  end
end
