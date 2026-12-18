# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::RecordingArchivesController < Api::V1::Accounts::JrcContactCenter::BaseController
  wrap_parameters false
  before_action -> { response.headers['Cache-Control'] = 'private, no-store' }
  before_action -> { response.headers['X-Content-Type-Options'] = 'nosniff' }

  rescue_from Pabx::Error, with: :provider_failure
  rescue_from ActiveRecord::StatementInvalid, ActiveRecord::RecordInvalid, with: :audit_failure

  def create
    authorize_contact_center!(:recordings_download?)
    raise JrcContactCenter::OperationError, 'invalid_recording_archive' unless request.request_parameters.keys == ['items']

    result = JrcContactCenter::RecordingArchives.new(context: pundit_user).call(items: params[:items])
    identify(result)
    send_data result.bytes, type: 'application/zip', filename: 'gravacoes-selecionadas.zip', disposition: 'attachment'
  end

  private

  def identify(result)
    response.headers.merge!('X-Jrc-Recording-Archive-Account' => result.account_id,
                            'X-Jrc-Recording-Archive-Selection' => result.selection_sha256,
                            'X-Jrc-Recording-Archive-Sha256' => result.sha256,
                            'X-Jrc-Recording-Archive-Count' => result.entry_count.to_s,
                            'X-Jrc-Recording-Archive-Bytes' => result.bytes.bytesize.to_s)
  end

  def provider_failure
    render json: base_payload.merge(error: 'recording_archive_provider_unavailable'), status: :service_unavailable
  end

  def audit_failure
    render json: base_payload.merge(error: 'recording_archive_audit_unavailable'), status: :service_unavailable
  end
end
