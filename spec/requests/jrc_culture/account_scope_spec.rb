# frozen_string_literal: true

require 'rails_helper'
require 'rake'
require 'tempfile'
require 'caxlsx'

RSpec.describe 'Manual de Cultura in accounts without CRM structure', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:account_user, account: account, role: :administrator) }
  let(:employee) { create(:account_user, account: account) }
  let(:api) { "/portal/manual-de-cultura/api/accounts/#{account.id}" }
  let(:session) { '/portal/manual-de-cultura/session' }
  let(:admin_headers) { admin.user.create_new_auth_token }
  let(:employee_headers) { employee.user.create_new_auth_token }
  let(:pdf) { "%PDF-1.7\nmanual sintético\n%%EOF".b }

  def grant!(member, role)
    JrcCulture::Grant.create!(account: member.account, account_user: member, role: role)
  end

  def upload(bytes, name, content_type)
    file = Tempfile.new(name)
    file.binmode
    file.write(bytes)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, content_type, true, original_filename: name)
  ensure
    file&.close
  end

  def clean_scanner
    scanner = instance_double(JrcServiceDesk::AttachmentScanner)
    allow(JrcServiceDesk::AttachmentScanner).to receive(:new).and_return(scanner)
    allow(scanner).to receive(:scan) do |blob|
      { 'service_desk_scan_state' => 'clean', 'service_desk_scan_sha256' => Digest::SHA256.hexdigest(blob.download),
        'service_desk_scan_adapter' => 'clamav-instream-v1', 'service_desk_scanned_at' => Time.current.iso8601 }
    end
  end

  def publish!(name, manual_id: nil)
    post "#{api}/admin/versions", headers: admin_headers, params: {
      manual_id: manual_id, title: name, unit_ids: ['account'], pdf: upload(pdf, 'manual.pdf', 'application/pdf')
    }.compact
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('id')
    post "#{api}/admin/versions/#{id}/transition", params: { transition: 'publish' }, headers: admin_headers, as: :json
    expect(response).to have_http_status(:ok)
    JrcCulture::Version.find(id)
  end

  it 'publishes written content directly and requires the readers to acknowledge the published version' do
    grant!(admin, 'administrator')
    grant = grant!(employee, 'employee')
    post "#{api}/admin/versions", headers: admin_headers, params: {
      title: 'Procedimento interno', unit_ids: ['account'], publish: true, category: 'procedure',
      document_code: 'POP-01', department: 'Suporte', review_on: '2027-01-15', content: 'Leia este procedimento.',
      owner_name: 'Responsável de teste', tags: 'suporte, atendimento', reading_days: 7
    }, as: :json

    expect(response).to have_http_status(:created)
    data = response.parsed_body
    expect(data).to include('state' => 'published', 'category' => 'procedure', 'document_code' => 'POP-01', 'review_on' => '2027-01-15')
    id = data.fetch('id')
    get "#{api}/manuals", headers: employee_headers, as: :json
    expect(response.parsed_body.fetch('entries')).to contain_exactly(include(
      'id' => id, 'has_content' => true, 'confirmed_at' => nil, 'company' => account.name, 'reading_days' => 7,
      'reading_due_on' => (Time.current.in_time_zone('America/Sao_Paulo').to_date + 7).iso8601,
      'owner_name' => 'Responsável de teste', 'tags' => 'suporte, atendimento'
    ))
    get "#{api}/versions/#{id}/content", headers: employee_headers, as: :json
    expect(response.parsed_body).to eq('content' => 'Leia este procedimento.')

    post "#{api}/versions/#{id}/confirm", params: { grant_id: grant.id }, headers: employee_headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('confirmed_at')).to be_present
  end

  it 'serves a protected MP4 range and moves the viewer from pending to confirmed for that version' do
    clean_scanner
    grant!(admin, 'administrator')
    grant = grant!(employee, 'employee')
    video = [20].pack('N') + "ftypisom\0\0\0\0mp42" + [8].pack('N') + 'mdat'
    post "#{api}/admin/versions", headers: admin_headers, params: {
      title: 'Vídeo interno', unit_ids: ['account'], publish: true,
      mp4_files: [upload(video, 'treinamento.mp4', 'video/mp4')]
    }
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('id')
    expect(response.parsed_body.fetch('files')).to contain_exactly(include('kind' => 'mp4'))

    other_headers = create(:account_user, account: account).user.create_new_auth_token
    get "#{api}/versions/#{id}/files/mp4", headers: other_headers
    expect(response).to have_http_status(:not_found)

    get "#{api}/versions/#{id}/files/mp4", headers: employee_headers.merge('Range' => 'bytes=0-7')
    expect(response).to have_http_status(:partial_content)
    expect(response.media_type).to eq('video/mp4')
    expect(response.headers.fetch('Content-Range')).to eq("bytes 0-7/#{video.bytesize}")
    expect(response.body.b).to eq(video.byteslice(0, 8))

    report = "#{api}/admin/report"
    get report, headers: admin_headers, params: { version_id: id, state: 'pending' }, as: :json
    expect(response.parsed_body.fetch('rows').size).to eq(1)
    post "#{api}/versions/#{id}/confirm", headers: employee_headers,
                                         params: { grant_id: grant.id, signature_method: 'drawn' }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    strokes = [[[10, 20], [80, 90]]]
    post "#{api}/versions/#{id}/confirm", headers: employee_headers,
                                         params: { grant_id: grant.id, signature_method: 'drawn', signature_strokes: strokes, save_signature: true }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('signature_method' => 'drawn')
    expect(response.parsed_body.fetch('confirmed_at')).to be_present
    participation = JrcCulture::Participation.find_by!(version_id: id, grant: grant)
    expect(participation.signature_strokes).to eq(strokes)

    get "#{api}/signature", headers: employee_headers, as: :json
    expect(response.parsed_body.fetch('strokes')).to eq(strokes)
    get "#{api}/signature", headers: other_headers, as: :json
    expect(response).to have_http_status(:not_found)

    get "#{api}/confirmations/#{participation.id}/receipt", headers: employee_headers
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('application/pdf')
    expect(response.headers.fetch('Content-Disposition')).to start_with('attachment')
    expect(response.body).to start_with('%PDF')
    get "#{api}/admin/confirmations/#{participation.id}/receipt", headers: admin_headers
    expect(response).to have_http_status(:ok)
    expect(response.headers.fetch('Content-Disposition')).to start_with('inline')
    get "#{api}/admin/confirmations/#{participation.id}/receipt", headers: employee_headers
    expect(response).to have_http_status(:not_found)
    get "#{api}/confirmations/#{participation.id}/receipt", headers: other_headers
    expect(response).to have_http_status(:not_found)

    participation.version.update!(state: 'inactive')
    next_version = participation.version.manual.versions.create!(
      number: 2, title: 'Treinamento seguinte', state: 'published', published_at: Time.current
    )
    next_version.audiences.create!(unit_id: nil)
    next_version.participations.create!(grant: grant)
    post "#{api}/versions/#{next_version.id}/confirm", headers: employee_headers,
                                                      params: { grant_id: grant.id, signature_method: 'saved' }, as: :json
    expect(response).to have_http_status(:ok)
    reused = next_version.participations.find_by!(grant: grant)
    expect(reused.signature_strokes).to eq(strokes)

    delete "#{api}/signature", headers: employee_headers, as: :json
    expect(response).to have_http_status(:no_content)
    expect(JrcCulture::SavedSignature.where(account_user: employee)).not_to exist
    expect(participation.reload.signature_strokes).to eq(strokes)
    expect(reused.reload.signature_strokes).to eq(strokes)
    get "#{api}/confirmations/#{participation.id}/receipt", headers: employee_headers
    expect(response).to have_http_status(:ok)

    get report, headers: admin_headers, params: { version_id: id, state: 'pending' }, as: :json
    expect(response.parsed_body.fetch('rows')).to be_empty
    get report, headers: admin_headers, params: { version_id: id, state: 'confirmed' }, as: :json
    expect(response.parsed_body.fetch('rows').size).to eq(1)
  end

  it 'requires the configured evidence and renders the private photo with the signed receipt' do
    clean_scanner
    grant!(admin, 'administrator')
    grant = grant!(employee, 'employee')
    post "#{api}/admin/versions", headers: admin_headers, params: {
      title: 'Treinamento com evidências', unit_ids: ['account'], publish: true,
      evidence_mode: 'both', pdf_files: [upload(pdf, 'manual.pdf', 'application/pdf')]
    }
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('id')
    expect(response.parsed_body.fetch('evidence_mode')).to eq('both')
    strokes = [[[10, 20], [80, 90]]]
    post "#{api}/versions/#{id}/confirm", headers: employee_headers,
                                         params: { grant_id: grant.id, signature_method: 'drawn', signature_strokes: strokes }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    jpeg = Vips::Image.black(32, 32).jpegsave_buffer
    post "#{api}/versions/#{id}/confirm", headers: employee_headers, params: {
      grant_id: grant.id, signature_method: 'drawn', signature_strokes: strokes.to_json,
      document_photo: upload(jpeg, 'evidencia.jpg', 'image/jpeg')
    }
    expect(response).to have_http_status(:ok)
    row = JrcCulture::Participation.find_by!(version_id: id, grant: grant)
    expect(row.document_photo_blob.metadata).to include(JrcCulture::Files::MARKER => true)
    expect(row.signature_strokes).to eq(strokes)
    get "#{api}/confirmations/#{row.id}/receipt", headers: employee_headers
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('/Subtype /Image')
  end

  it 'requires an explicit Manual grant even for native administrators and accepts the dashboard session once granted' do
    get session, as: :json
    expect(response).to have_http_status(:unauthorized)
    cookies['cw_d_session_info'] = admin_headers.to_json
    get session, as: :json
    expect(response).to have_http_status(:forbidden)

    grant!(admin, 'administrator')
    get session, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('accounts')).to contain_exactly(
      a_hash_including('id' => account.id, 'administrator' => true, 'employee' => false)
    )
    get "#{api}/admin/setup", as: :json
    expect(response.parsed_body.fetch('units').pluck('id')).to eq(['account'])
    expect(account.jrc_crm_business_units).to be_empty
    expect(account.jrc_crm_user_business_units).to be_empty
    expect(account.master_companies).to be_empty
  end

  it 'publishes to explicitly enabled employees, reuses the dashboard login, and keeps confirmations per version' do
    clean_scanner
    grant!(admin, 'administrator')
    first = publish!('Manual de Cultura')
    external = create(:account_user)
    post "#{api}/admin/roster", params: { unit_id: 'account', member_id: external.id }, headers: admin_headers, as: :json
    expect(response).to have_http_status(:not_found)

    get "#{api}/manuals", headers: employee_headers, as: :json
    expect(response).to have_http_status(:not_found)
    post "#{api}/admin/roster", params: { unit_id: 'account', member_id: employee.id }, headers: admin_headers, as: :json
    expect(response).to have_http_status(:created)
    grant_id = response.parsed_body.fetch('id')

    cookies['cw_d_session_info'] = employee_headers.to_json
    get session, as: :json
    expect(response.parsed_body.fetch('accounts')).to contain_exactly(
      a_hash_including('id' => account.id, 'administrator' => false, 'employee' => true)
    )
    get "#{api}/manuals", as: :json
    expect(response.parsed_body.fetch('entries')).to contain_exactly(
      a_hash_including('id' => first.id, 'grant_id' => grant_id, 'unit' => 'Conta inteira', 'confirmed_at' => nil)
    )
    get "#{api}/versions/#{first.id}/files/pdf"
    expect(response.body.b).to eq(pdf)
    2.times do
      post "#{api}/versions/#{first.id}/confirm", params: { grant_id: grant_id }, as: :json
      expect(response).to have_http_status(:ok)
    end
    expect(JrcCulture::Event.where(account: account, action: 'awareness_confirmed').count).to eq(1)
    cookies.delete('cw_d_session_info')

    get "#{api}/admin/report", headers: admin_headers, params: { unit_id: 'account' }
    expect(response.parsed_body.fetch('summary')).to include('total' => 1, 'confirmed' => 1)
    expect(response.parsed_body.dig('summary', 'distribution', 0)).to include('unit_id' => 'account', 'confirmed' => 1)
    second = publish!('Manual atualizado', manual_id: first.manual_id)
    get "#{api}/manuals", headers: employee_headers, as: :json
    history = response.parsed_body.fetch('entries')
    expect(history.pluck('id', 'current')).to eq([[second.id, true], [first.id, false]])
    expect(history.last['confirmed_at']).to be_present

    delete "#{api}/admin/roster/#{grant_id}", headers: admin_headers, as: :json
    get "#{api}/versions/#{first.id}/files/pdf", headers: employee_headers
    expect(response).to have_http_status(:not_found)
    expect(first.participations.confirmed.exists?(grant_id: grant_id)).to be(true)
  end

  it 'publishes multiple Word files without a PDF and protects each download' do
    clean_scanner
    grant!(admin, 'administrator')
    grant!(employee, 'employee')
    docx = Zip::OutputStream.write_buffer do |archive|
      archive.put_next_entry('[Content_Types].xml')
      archive.write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' \
                    '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>' \
                    '</Types>')
      archive.put_next_entry('word/document.xml')
      archive.write('<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body/></w:document>')
    end.string
    content_type = JrcCulture::Files::TYPES.fetch('docx')

    post "#{api}/admin/versions", headers: admin_headers, params: {
      title: 'Manual com material Word', unit_ids: ['account'],
      docx_files: [upload(docx, 'material.docx', content_type), upload(docx, 'orientacoes.docx', content_type)]
    }
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch('id')
    files = response.parsed_body.fetch('files')
    expect(files.pluck('kind', 'filename')).to eq([%w[docx material.docx], %w[docx orientacoes.docx]])
    second = files.last.fetch('id')
    expect(files.pluck('id').uniq.size).to eq(2)

    get "#{api}/admin/versions/#{id}/files/docx", headers: admin_headers
    expect(response).to have_http_status(:ok)
    expect(response.body.b).to eq(docx)

    get "#{api}/versions/#{id}/files/docx", headers: employee_headers
    expect(response).to have_http_status(:not_found)

    post "#{api}/admin/versions/#{id}/transition", params: { transition: 'publish' }, headers: admin_headers, as: :json
    expect(response).to have_http_status(:ok)
    get "#{api}/versions/#{id}/files/docx", headers: employee_headers, params: { asset_id: second }
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq(content_type)
    expect(response.headers['Content-Disposition']).to include('attachment', 'orientacoes.docx')
    expect(response.body.b).to eq(docx)
    get "#{api}/versions/#{id}/files/pdf", headers: employee_headers, params: { asset_id: second }
    expect(response).to have_http_status(:not_found)
    get "#{api}/versions/#{id}/files/docx", headers: employee_headers, params: { asset_id: second + 1 }
    expect(response).to have_http_status(:not_found)

    post "#{api}/admin/versions", headers: admin_headers, params: { title: 'Sem anexos', unit_ids: ['account'] }
    expect(response).to have_http_status(:unprocessable_entity)

    post "#{api}/admin/versions", headers: admin_headers, params: {
      title: 'Arquivo incompatível', unit_ids: ['account'],
      pdf: upload(pdf, 'manual.pdf', 'application/pdf'), docx: upload(pdf, 'invalido.docx', content_type)
    }
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'limits imports and original downloads to explicitly authorized administrators in that account' do
    clean_scanner
    grant!(admin, 'administrator')
    grant!(employee, 'employee')
    other_admin = create(:account_user, role: :administrator)
    grant!(other_admin, 'administrator')
    other_headers = other_admin.user.create_new_auth_token
    book = Axlsx::Package.new
    book.workbook.add_worksheet do |sheet|
      sheet.add_row(['EMAIL', 'SETOR', 'EMPRESA REGISTRADA'])
      sheet.add_row([employee.user.email, 'Operações', 'Empresa no cadastro de RH'])
      sheet.add_row([other_admin.user.email, 'Outros', 'Outra Empresa do Grupo'])
    end
    files = "#{api}/admin/imports"
    workbook = book.to_stream.read
    post files, headers: admin_headers, params: {
      unit_id: 'account', file: upload(workbook, 'colaboradores.xlsx', JrcCulture::Files::TYPES.fetch('xlsx'))
    }
    expect(response).to have_http_status(:created)
    payload = response.parsed_body
    expect(payload.fetch('rows').pluck('status')).to eq(%w[matched unmatched])
    id = payload.fetch('id')
    options = { selections: [{ line: 2, member_id: employee.id }] }
    post "#{files}/#{id}/apply", headers: admin_headers, params: options, as: :json
    expect(response.parsed_body.fetch('result')).to eq('applied' => 1, 'skipped' => 1)
    get "#{files}/#{id}/file", headers: admin_headers
    expect(response.body.b).to eq(workbook)
    get "#{files}/#{id}/file", headers: employee_headers
    expect(response).to have_http_status(:not_found)
    get "#{files}/#{id}/file", headers: other_headers
    expect(response).to have_http_status(:not_found)
    get "/portal/manual-de-cultura/api/accounts/#{other_admin.account_id}/admin/imports/#{id}/file", headers: other_headers
    expect(response).to have_http_status(:not_found)
  end

  it 'does not turn an account-level grant into a bypass when corporate units are configured' do
    grant!(admin, 'administrator')
    grant!(employee, 'employee')
    company = account.master_companies.create!(name: 'Empresa interna de teste', relationship_type: 'internal')
    unit = account.jrc_crm_business_units.create!(name: 'Unidade de teste', code: 'u1', operating_company: company)
    get "#{api}/manuals", headers: employee_headers, as: :json
    expect(response).to have_http_status(:not_found)

    JrcCrm::UserBusinessUnit.create!(account: account, user: admin.user, scope: 'BUSINESS_UNIT', business_unit: unit,
                                    active: true, structure_managed: true)
    JrcCulture::Grant.create!(account: account, account_user: admin, role: 'administrator', unit: unit)
    get "#{api}/admin/setup", headers: admin_headers, as: :json
    expect(response.parsed_body.fetch('units').pluck('id')).to eq([unit.id])
    get "#{api}/admin/roster/directory", params: { unit_id: 'account' }, headers: admin_headers, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'bootstraps an audited administrator from an authorized native administrator with no CRM writes' do
    Rails.application.load_tasks unless Rake::Task.task_defined?('jrc_culture:administrator')
    task = Rake::Task['jrc_culture:administrator']
    with_modified_env(
      JRC_CULTURE_ACTION: 'grant', JRC_CULTURE_ACCOUNT_ID: account.id.to_s, JRC_CULTURE_ACTOR_ID: admin.user_id.to_s,
      JRC_CULTURE_MEMBER_ID: employee.id.to_s, JRC_CULTURE_UNIT_ID: 'account'
    ) do
      expect { task.invoke }.to output(/Manual de Cultura: grant/).to_stdout
    end
    grant = JrcCulture::Grant.find_by!(account_user: employee, unit_id: nil, role: 'administrator')
    expect(JrcCulture::Event.where(account: account, actor_id: admin.user_id, action: 'administrator_grant', subject_id: grant.id)).to exist
    expect(account.jrc_crm_user_business_units).to be_empty
    expect(employee.reload.role).to eq('agent')
  ensure
    task&.reenable
  end
end
