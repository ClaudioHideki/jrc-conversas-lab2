# frozen_string_literal: true

class JrcCulture::ManualsController < JrcCulture::BaseController
  rescue_from JrcCulture::Participations::VersionUnavailable do
    render json: { code: 'version_unavailable' }, status: :conflict
  end

  rescue_from JrcCulture::Participations::InvalidSignature do
    render json: { code: 'invalid_signature' }, status: :unprocessable_entity
  end

  def index
    entries = access.own_participations.includes(version: { assets: :blob }, grant: { unit: :operating_company })
    entries = entries.where(version_id: access.visible_versions.select(:id)).order(version_id: :desc, id: :desc)
    render json: { entries: entries.map { |row| participation_data(row) } }
  end

  def confirm
    row = JrcCulture::Participations.new(access).confirm!(
      version_id: params[:id], grant_id: params.require(:grant_id),
      method: params.fetch(:signature_method, 'profile'), strokes: submitted_strokes,
      save_signature: [true, 'true'].include?(params[:save_signature]), document_photo: params[:document_photo]
    )
    render json: participation_data(row)
  end

  def signature
    raise Pundit::NotAuthorizedError unless access.employee_grants.exists?

    no_store
    render json: { strokes: JrcCulture::SavedSignature.find_by(account_user: access.member)&.strokes }
  end

  def remove_signature
    raise Pundit::NotAuthorizedError unless access.employee_grants.exists?

    access.account.with_lock('FOR NO KEY UPDATE') do
      JrcCulture::SavedSignature.where(account_user: access.member).delete_all
    end
    head :no_content
  end

  def receipt
    send_receipt(access.own_participations.confirmed.find(params[:id]))
  end

  def file
    version = access.visible_versions.find(params[:id])
    asset = version_asset(version)
    disposition = %w[pdf mp4].include?(asset.kind) && params[:download] != '1' ? 'inline' : 'attachment'
    protected_file(asset.blob, disposition: disposition)
  end

  def content
    version = access.visible_versions.find(params[:id])
    render json: { content: version.content }
  end

  private

  def submitted_strokes
    strokes = params[:signature_strokes]
    return strokes unless strokes.is_a?(String)

    raise JrcCulture::Participations::InvalidSignature if strokes.bytesize > 30_000

    JSON.parse(strokes)
  rescue JSON::ParserError
    raise JrcCulture::Participations::InvalidSignature
  end

  def reading_due_on(version)
    return unless version.reading_days && version.published_at

    version.published_at.in_time_zone('America/Sao_Paulo').to_date + version.reading_days
  end

  def participation_data(row)
    unit = row.grant.unit
    company = unit&.operating_company&.name || access.account.name
    version_data(row.version).merge(participation_id: row.id, grant_id: row.grant_id, unit: unit&.name || JrcCulture::Access::ACCOUNT_SCOPE_LABEL,
                                    company: company, current: row.version.state == 'published',
                                    reading_due_on: reading_due_on(row.version), confirmed_at: row.confirmed_at,
                                    signature_method: row.signature_method, signer_name: row.signer_name)
  end
end
