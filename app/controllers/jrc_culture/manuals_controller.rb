# frozen_string_literal: true

class JrcCulture::ManualsController < JrcCulture::BaseController
  rescue_from JrcCulture::Participations::VersionUnavailable do
    render json: { code: 'version_unavailable' }, status: :conflict
  end

  def index
    entries = access.own_participations.includes(version: { assets: :blob }, grant: { unit: :operating_company })
    entries = entries.where(version_id: access.visible_versions.select(:id)).order(version_id: :desc, id: :desc)
    render json: { entries: entries.map { |row| participation_data(row) } }
  end

  def confirm
    row = JrcCulture::Participations.new(access).confirm!(version_id: params[:id], grant_id: params.require(:grant_id))
    render json: participation_data(row)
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

  def reading_due_on(version)
    return unless version.reading_days && version.published_at

    version.published_at.in_time_zone('America/Sao_Paulo').to_date + version.reading_days
  end

  def participation_data(row)
    unit = row.grant.unit
    company = unit&.operating_company&.name || access.account.name
    version_data(row.version).merge(grant_id: row.grant_id, unit: unit&.name || JrcCulture::Access::ACCOUNT_SCOPE_LABEL,
                                    company: company, current: row.version.state == 'published',
                                    reading_due_on: reading_due_on(row.version), confirmed_at: row.confirmed_at)
  end
end
