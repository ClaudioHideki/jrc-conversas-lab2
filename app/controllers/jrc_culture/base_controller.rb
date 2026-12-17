# frozen_string_literal: true

class JrcCulture::BaseController < ApplicationController
  include JrcCulture::NativeSession
  wrap_parameters false

  before_action :authenticate_user!
  before_action :set_access

  rescue_from Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound do
    render json: { code: 'unavailable' }, status: :not_found
  end

  rescue_from ActionController::ParameterMissing, ActiveRecord::RecordInvalid, JrcCulture::Files::Invalid, JrcCulture::Publications::Invalid,
              JrcCulture::Workbook::Invalid, JrcCulture::Imports::Invalid, JrcCulture::Report::Invalid do
    render json: { code: 'invalid_operation' }, status: :unprocessable_entity
  end

  private

  attr_reader :access

  def handle_with_exception
    yield
  ensure
    Current.reset
  end

  def set_access
    account = Account.find(params[:account_id])
    @access = JrcCulture::Access.new(account: account, user: current_user)
    Current.account = account
    Current.account_user = access.member
  end

  def send_receipt(participation, disposition: 'attachment')
    no_store
    response.headers['X-Content-Type-Options'] = 'nosniff'
    send_data JrcCulture::Receipt.new(participation).pdf,
              filename: "comprovante-ciencia-#{participation.id}.pdf", type: 'application/pdf', disposition: disposition
  end

  def version_data(version)
    {
      id: version.id, manual_id: version.manual_id, number: version.number, title: version.title, description: version.description,
      published_at: version.published_at,
      document_code: version.document_code, category: version.category, department: version.department, review_on: version.review_on,
      owner_name: version.owner_name, tags: version.tags, reading_days: version.reading_days,
      has_content: version.content.present?, evidence_mode: version.evidence_mode,
      files: version.assets.sort_by(&:id).map { |asset| { id: asset.id, kind: asset.kind, filename: asset.blob.filename.to_s } }
    }
  end

  def version_asset(version)
    assets = version.assets.where(kind: params[:kind])
    params.key?(:asset_id) ? assets.find(params[:asset_id]) : assets.order(:id).first!
  end

  def protected_file(blob, disposition: 'attachment')
    bytes = JrcCulture::Files.download(blob)
    response.headers['X-Content-Type-Options'] = 'nosniff'
    if disposition == 'inline' && blob.content_type == 'video/mp4'
      send_video(bytes, blob)
    else
      send_data bytes, filename: blob.filename.to_s, type: blob.content_type, disposition: disposition
    end
  end

  def send_video(bytes, blob)
    size = bytes.bytesize
    response.headers['Accept-Ranges'] = 'bytes'
    range_header = request.headers['Range']
    options = { filename: blob.filename.to_s, type: 'video/mp4', disposition: 'inline' }
    return send_data bytes, **options if range_header.blank?

    ranges = Rack::Utils.get_byte_ranges(range_header, size)
    unless ranges&.one?
      response.headers['Content-Range'] = "bytes */#{size}"
      return head :range_not_satisfiable
    end

    range = ranges.first
    response.headers['Content-Range'] = "bytes #{range.begin}-#{range.end}/#{size}"
    send_data bytes.byteslice(range), **options, status: :partial_content
  end
end
