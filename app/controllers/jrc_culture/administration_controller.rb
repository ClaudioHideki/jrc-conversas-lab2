# frozen_string_literal: true

class JrcCulture::AdministrationController < JrcCulture::BaseController
  before_action :require_admin

  def setup
    units = access.admin_units.includes(:operating_company).order(:name).map do |unit|
      { id: unit.id, name: unit.name, company_id: unit.company_id, company: unit.operating_company.name }
    end
    if access.admin_unit_ids.include?(nil)
      units << { id: JrcCulture::Access::ACCOUNT_SCOPE, name: JrcCulture::Access::ACCOUNT_SCOPE_LABEL,
                 company_id: nil, company: access.account.name }
    end
    scope_keys = units.pluck(:id)
    versions = access.admin_versions.includes(:audiences, assets: :blob).order(id: :desc).limit(200)
    render json: {
      units: units,
      versions: versions.map do |version|
        ids = version.audiences.map { |audience| audience.unit_id || JrcCulture::Access::ACCOUNT_SCOPE }
        version_data(version).merge(state: version.state, unit_ids: ids & scope_keys, manageable: ids.difference(scope_keys).empty?)
      end
    }
  end

  def report
    render json: JrcCulture::Report.new(access, report_filters).page
  end

  def receipt
    grants = JrcCulture::Grant.where(account: access.account, role: 'employee', unit_id: access.admin_unit_ids)
    participation = JrcCulture::Participation.confirmed.find_by!(
      id: params[:id], grant_id: grants.select(:id), version_id: access.admin_versions.select(:id)
    )
    send_receipt(participation, disposition: 'inline')
  end

  def export
    rows = JrcCulture::Export.new(JrcCulture::Report.new(access, report_filters).export_rows)
    type = params[:type]
    case type
    when 'xlsx' then send_data rows.xlsx, filename: 'manual-de-cultura-relatorio.xlsx', type: JrcCulture::Files::TYPES.fetch(type)
    when 'pdf' then send_data rows.pdf, filename: 'manual-de-cultura-relatorio.pdf', type: 'application/pdf'
    else head :bad_request
    end
  end

  def create_version
    details = params.permit(:document_code, :category, :department, :review_on, :content, :owner_name, :tags, :reading_days, :evidence_mode)
                    .to_h.symbolize_keys
    fields = params.permit(:manual_id, :title, :description, :pdf, :pptx, :docx, :publish,
                           unit_ids: [], pdf_files: [], pptx_files: [], docx_files: [], xlsx_files: [], mp4_files: [])
    version = JrcCulture::Publications.new(access).create!(
      manual_id: fields[:manual_id], title: fields[:title], description: fields[:description].to_s,
      unit_ids: fields[:unit_ids], pdf: fields[:pdf_files] || fields[:pdf],
      pptx: fields[:pptx_files] || fields[:pptx], docx: fields[:docx_files] || fields[:docx], xlsx: fields[:xlsx_files],
      mp4: fields[:mp4_files], details: details, publish: fields[:publish] == 'true' || fields[:publish] == true
    )
    render json: version_data(version).merge(state: version.state), status: :created
  end

  def transition
    version = JrcCulture::Publications.new(access).transition!(params[:id], params.require(:transition))
    render json: version_data(version).merge(state: version.state)
  end

  def file
    version = access.admin_versions.find(params[:id])
    protected_file(version_asset(version).blob)
  end

  def content
    version = access.admin_versions.find(params[:id])
    render json: { content: version.content }
  end

  private

  def report_filters
    params.permit(:company_id, :unit_id, :department, :culture_person_query, :version_id, :state, :from, :to, :page)
  end

  def require_admin
    access.admin!
  end
end
