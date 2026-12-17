# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Service Desk asset catalog', type: :request do
  include_context 'JRC Service Desk domain'

  let(:path) { "/api/v1/accounts/#{sd_account.id}/jrc_service_desk/resources" }
  let(:headers) { sd_user.create_new_auth_token }
  let(:definition) do
    { key: 'print_technology', name: 'Tecnologia de impressão', type: 'select', options: ['Laser', 'Jato de tinta', 'Térmica'],
      active: true, required: true, filterable: true, searchable: true, exportable: true }
  end

  before { sd_as_admin! }

  it 'creates categories and subcategories, validates and filters typed values, and exports their fields' do
    post "#{path}/categories", params: { unit_id: sd_unit.id, category: { name: 'Impressoras', icon: 'printer' } },
                               headers: headers, as: :json
    expect(response).to have_http_status(:ok), response.body
    parent = response.parsed_body.dig('category', 'id')
    post "#{path}/categories", params: { unit_id: sd_unit.id, category: { name: 'Impressoras de escritório', parent_id: parent,
      field_definitions: [definition] } }, headers: headers, as: :json
    expect(response).to have_http_status(:ok), response.body
    category = response.parsed_body.fetch('category')
    expect(category.fetch('parent_id')).to eq(parent)
    category_id = category.fetch('id')

    values = { resource_kind: 'asset', name: 'Impressora de teste', priority: 'normal', asset_category_id: category_id }
    post path, params: { unit_id: sd_unit.id, resource: values }, headers: headers.merge('Idempotency-Key' => 'missing-print'), as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    post path, params: { unit_id: sd_unit.id, resource: values.merge(custom_values: { print_technology: 'Laser' }) },
               headers: headers.merge('Idempotency-Key' => 'valid-print'), as: :json
    expect(response).to have_http_status(:created), response.body
    id = response.parsed_body.dig('resource', 'id')
    filters = { unit_id: sd_unit.id, resource_kind: 'asset', asset_category_id: category_id }

    get path, params: filters.merge(query: 'Laser', custom_filters: { print_technology: 'Laser' }), headers: headers
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([id])
    get "#{path}/export", params: filters.merge(file_format: 'xlsx'), headers: headers
    expect(response).to have_http_status(:ok), response.body
    expect(response.body).to start_with('PK')

    patch "#{path}/categories/#{category_id}", params: { unit_id: sd_unit.id, expected_lock_version: category.fetch('lock_version'),
      category: { field_definitions: [definition.merge(active: false)] } }, headers: headers, as: :json
    expect(response).to have_http_status(:ok), response.body
    expect(JrcServiceDesk::OperationalResource.find(id).custom_values).to eq('print_technology' => 'Laser')
  end

  it 'rejects a category owned by another unit' do
    category = JrcServiceDesk::AssetCategory.create!(account: sd_foreign_account, unit: sd_foreign_unit, name: 'Outside')
    post path, params: { unit_id: sd_unit.id, resource: { resource_kind: 'asset', name: 'Unsafe', priority: 'normal', asset_category_id: category.id } },
               headers: headers.merge('Idempotency-Key' => 'foreign-category'), as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'previews a CSV without credentials, stages an import field and skips the same import twice' do
    category = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Impressoras')
    Tempfile.create(%w[equipment .csv]) do |file|
      file.write("Nome,Série,Tecnologia,Senha\nImpressora teste,LAB-01,Laser,test-only-secret\n")
      file.flush
      upload = -> { Rack::Test::UploadedFile.new(file.path, 'text/csv') }
      post "#{path}/import/preview", params: { unit_id: sd_unit.id, file: upload.call }, headers: headers
      expect(response).to have_http_status(:ok), Nokogiri::HTML(response.body).css('h1, .exception-message .message').map { |node| node.text.squish }.join(' ')
      preview = response.parsed_body
      expect(preview.fetch('sheets').first.fetch('columns')).to eq('0' => 'Nome', '1' => 'Série', '2' => 'Tecnologia')
      expect(response.body).not_to include('test-only-secret')
      expect(category.reload.field_definitions).to be_empty

      mappings = [{ sheet: 'CSV', category_id: category.id, columns: { '0' => 'name', '1' => 'serial', '2' => 'custom:print_technology' },
                    new_fields: [definition.merge(importable: true)] }].to_json
      post "#{path}/import/review", params: { unit_id: sd_unit.id, file: upload.call, digest: preview.fetch('digest'), mappings: mappings },
                                   headers: headers
      expect(response).to have_http_status(:ok), response.body
      expect(response.parsed_body).to include('ready' => 1, 'units' => 1)
      expect(category.reload.field_definitions).to be_empty
      expect(category.operational_resources).to be_empty
      2.times do |index|
        post "#{path}/import/confirm", params: { unit_id: sd_unit.id, file: upload.call, digest: preview.fetch('digest'), mappings: mappings },
                                      headers: headers
        expect(response).to have_http_status(:ok), Nokogiri::HTML(response.body).css('h1, .exception-message .message').map { |node| node.text.squish }.join(' ')
        expect(response.parsed_body.fetch('imported')).to eq(index.zero? ? 1 : 0)
      end
      asset = category.operational_resources.sole
      expect(asset.custom_values).to eq('print_technology' => 'Laser')
      expect(asset.details.fetch('import_origin')).to include('sheet' => 'CSV', 'row' => 2)
      post "#{path}/import/batches/#{asset.asset_import_batch_id}/reverse", params: { unit_id: sd_unit.id }, headers: headers, as: :json
      expect(response).to have_http_status(:ok), response.body
      expect(asset.reload.state).to eq('retired')
    end
  end

  it 'imports multiple XLSX worksheets into their own categories and reverses the batch' do
    notebook = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Notebooks')
    headset = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Headsets', tracking: 'quantity')
    workbook = Axlsx::Package.new
    workbook.workbook.add_worksheet(name: 'Notebooks') do |sheet|
      sheet.add_row %w[Nome Série Senha]
      sheet.add_row ['Notebook fictício', '00001', 'synthetic-private-value'], types: [:string, :string, :string]
      sheet.add_row ['Notebook repetido', '00001', nil], types: [:string, :string, :string]
    end
    workbook.workbook.add_worksheet(name: 'Headsets') do |sheet|
      sheet.add_row %w[Nome Quantidade]
      sheet.add_row ['Headset fictício', 3]
    end

    Tempfile.create(%w[inventory .xlsx]) do |file|
      workbook.serialize(file.path)
      upload = -> { Rack::Test::UploadedFile.new(file.path, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet') }
      post "#{path}/import/preview", params: { unit_id: sd_unit.id, file: upload.call }, headers: headers
      expect(response).to have_http_status(:ok)
      preview = response.parsed_body
      expect(preview.fetch('sheets').first.fetch('columns')).to eq('A' => 'Nome', 'B' => 'Série')
      expect(response.body).not_to include('synthetic-private-value')
      mappings = [
        { sheet: 'Notebooks', category_id: notebook.id, columns: { 'A' => 'name', 'B' => 'serial' } },
        { sheet: 'Headsets', category_id: headset.id, columns: { 'A' => 'name', 'B' => 'physical_quantity' } }
      ].to_json
      parameters = { unit_id: sd_unit.id, digest: preview.fetch('digest'), mappings: mappings }
      post "#{path}/import/review", params: parameters.merge(file: upload.call), headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include('ready' => 2, 'units' => 4)
      expect(response.parsed_body.fetch('skipped')).to contain_exactly(include('reason' => 'duplicate'))
      expect(notebook.operational_resources).to be_empty
      expect(headset.operational_resources).to be_empty

      post "#{path}/import/confirm", params: parameters.merge(file: upload.call), headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('imported')).to eq(2)
      batch_id = response.parsed_body.fetch('batch_id')
      post "#{path}/import/preview", params: { unit_id: sd_unit.id, file: upload.call }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('sheets').first.fetch('saved_mapping')).to include(
        'category_id' => notebook.id, 'columns' => { 'A' => 'name', 'B' => 'serial' }
      )
      expect(notebook.operational_resources.reload.sole.details.fetch('serial')).to eq('00001')
      expect(headset.operational_resources.reload.sole.physical_quantity).to eq(3)

      post "#{path}/import/batches/#{batch_id}/reverse", params: { unit_id: sd_unit.id }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(JrcServiceDesk::OperationalResource.where(asset_import_batch_id: batch_id).pluck(:state)).to eq(%w[retired retired])
    end
  end

  it 'enforces status transitions and validates a unit reference in the active account' do
    category = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Notebooks',
      status_transitions: { 'available' => ['in_use'] },
      field_definitions: [{ 'key' => 'assigned_unit', 'name' => 'Unidade', 'type' => 'unit_reference' }])
    values = { resource_kind: 'asset', name: 'Notebook', priority: 'normal', asset_category_id: category.id,
               operational_status: 'available' }
    post path, params: { unit_id: sd_unit.id, resource: values.merge(custom_values: { assigned_unit: sd_foreign_unit.id.to_s }) },
               headers: headers.merge('Idempotency-Key' => 'foreign-unit-ref'), as: :json
    expect(response).to have_http_status(:not_found)

    post path, params: { unit_id: sd_unit.id, resource: values.merge(custom_values: { assigned_unit: sd_unit.id.to_s }) },
               headers: headers.merge('Idempotency-Key' => 'valid-unit-ref'), as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.dig('resource', 'id')
    patch "#{path}/#{id}", params: { unit_id: sd_unit.id, expected_lock_version: 0, resource: { operational_status: 'disposed' } },
                          headers: headers, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    patch "#{path}/#{id}", params: { unit_id: sd_unit.id, expected_lock_version: 0, resource: { operational_status: 'in_use' } },
                          headers: headers, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('resource', 'operational_status')).to eq('in_use')
  end

  it 'keeps a field attachment behind asset authorization and the malware scan' do
    category = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Impressoras',
      field_definitions: [{ 'key' => 'manual', 'name' => 'Manual', 'type' => 'attachment' }])
    post path, params: { unit_id: sd_unit.id, resource: { resource_kind: 'asset', name: 'Printer', priority: 'normal',
      asset_category_id: category.id } }, headers: headers.merge('Idempotency-Key' => 'printer-file'), as: :json
    expect(response).to have_http_status(:created)
    asset_id = response.parsed_body.dig('resource', 'id')
    Tempfile.create(%w[asset-manual .txt]) do |file|
      contents = 'Synthetic manual'
      file.write(contents)
      file.flush
      upload = Rack::Test::UploadedFile.new(file.path, 'text/plain')
      post "#{path}/#{asset_id}/asset_files", params: { field: 'manual', file: upload }, headers: headers
      expect(response).to have_http_status(:created)
      get "#{path}/#{asset_id}/asset_files", headers: headers
      expect(response).to have_http_status(:ok)
      item = response.parsed_body.fetch('items').sole
      expect(item).to include('field' => 'manual', 'ready' => false)
      url = "#{path}/#{asset_id}/asset_files/#{item.fetch('id')}"
      get url, headers: headers
      expect(response).to have_http_status(:conflict)

      blob = JrcServiceDesk::OperationalResource.find(asset_id).asset_files.blobs.sole
      blob.update!(metadata: blob.metadata.merge('service_desk_scan_state' => 'clean',
        'service_desk_scan_adapter' => 'clamav-instream-v1', 'service_desk_scan_sha256' => Digest::SHA256.hexdigest(contents),
        'service_desk_scanned_at' => Time.current.iso8601))
      expect(JrcServiceDesk::ProtectedBlobAccess.new(blob: blob, user: sd_user)).not_to be_allowed
      get url, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.body).to eq(contents)
    end
  end

  it 'imports the JRC workbook directly, accepting the download suffix and routing mixed assets' do
    mobile = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Celulares')
    monitor = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Monitores')
    workbook = Axlsx::Package.new
    workbook.workbook.add_worksheet(name: 'APARELHOS CELULAR') do |sheet|
      sheet.add_row %w[GLPI Status Aparelho Valor Cor IMEI Senha]
      sheet.add_row [nil, 'EM USO', 'Celular LAB', nil, nil, '00001', 'synthetic-secret'], types: Array.new(7, :string)
    end
    workbook.workbook.add_worksheet(name: 'MONITORES_iPAD') do |sheet|
      sheet.add_row [nil, nil, nil, nil, nil, nil, 'Modelo']
      sheet.add_row [nil, nil, nil, nil, nil, nil, 'Monitor LAB']
      sheet.add_row [nil, nil, nil, nil, nil, nil, 'Modelo sem identificação']
    end

    Tempfile.create(%w[jrc .xlsx]) do |file|
      workbook.serialize(file.path)
      upload = -> do
        Rack::Test::UploadedFile.new(file.path, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                                    original_filename: 'CONTROLE  DOS EQUIPAMENTOS JRC_ATUALIZADO (1).xlsx')
      end
      post "#{path}/import/jrc", params: { unit_id: sd_unit.id, file: upload.call }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('imported')).to eq(2)
      expect(response.parsed_body.fetch('skipped')).to contain_exactly(include('reason' => 'unclassified'))
      expect(mobile.operational_resources.sole.details.fetch('serial')).to eq('00001')
      expect(monitor.operational_resources.sole.name).to eq('Monitor LAB')
      expect(mobile.operational_resources.sole.details.to_s).not_to include('synthetic-secret')

      post "#{path}/import/jrc", params: { unit_id: sd_unit.id, file: upload.call }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('imported')).to eq(0)

      mobile_asset = mobile.operational_resources.sole
      expect(mobile_asset.operational_status).to eq('in_use')
      mobile_asset.update!(operational_status: nil)
      monitor.operational_resources.sole.update!(operational_status: 'maintenance')

      expect do
        post "#{path}/import/jrc", params: { unit_id: sd_unit.id, file: upload.call, reconcile: 'true' }, headers: headers
      end.not_to change(JrcServiceDesk::OperationalResource, :count)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include('imported' => 0, 'updated' => 1)
      expect(mobile_asset.reload.operational_status).to eq('in_use')
      expect(mobile_asset.history.last.fetch('action')).to eq('updated')
      expect(monitor.operational_resources.sole.operational_status).to eq('maintenance')

      mobile_asset.update!(operational_status: 'maintenance')
      workbook.workbook.worksheets.first.add_row [nil, 'EM USO', 'Sem cadastro', nil, nil, '00002']
      workbook.serialize(file.path)
      expect do
        post "#{path}/import/jrc", params: { unit_id: sd_unit.id, file: upload.call, reconcile: 'true' }, headers: headers
      end.not_to change(JrcServiceDesk::OperationalResource, :count)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('updated')).to eq(0)
      expect(response.parsed_body.fetch('skipped')).to include(include('reason' => 'no_safe_status_match'))
      expect(mobile_asset.reload.operational_status).to eq('maintenance')
    end
  end

  it 'filters rows by inventory indicators and column values while preserving facet totals' do
    category = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Periféricos', tracking: 'both')
    [
      { name: 'Mouse estoque', operational_status: 'stock', physical_quantity: 3, details: { serial: 'ABC-123' } },
      { name: 'Mouse em uso', operational_status: 'in_use', details: { serial: 'DEF-456' } },
      { name: 'Mouse estoque reserva', operational_status: 'stock', details: { serial: 'GHI-789' } }
    ].each_with_index do |attributes, index|
      resource = attributes.merge(resource_kind: 'asset', priority: 'normal', asset_category_id: category.id)
      post path, params: { unit_id: sd_unit.id, resource: resource }, headers: headers.merge('Idempotency-Key' => "facet-#{index}"), as: :json
      expect(response).to have_http_status(:created)
    end

    params = { unit_id: sd_unit.id, resource_kind: 'asset', asset_category_id: category.id, inventory_facets: 'true' }
    get path, params: params.merge(operational_status: 'stock'), headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('name')).to match_array(['Mouse estoque', 'Mouse estoque reserva'])
    expect(response.parsed_body.dig('meta', 'total')).to eq(2)
    expect(response.parsed_body.dig('summary', 'total')).to eq(2)
    expect(response.parsed_body.dig('inventory_facets_summary', 'total')).to eq(3)
    expect(response.parsed_body.dig('inventory_summary', 'by_status')).to include('stock' => 4, 'in_use' => 1)

    get path, params: params.merge(operational_status: 'stock', serial: 'ABC-1', priority: 'normal'), headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('name')).to eq(['Mouse estoque'])
    expect(response.parsed_body.dig('inventory_facets_summary', 'total')).to eq(1)
  end

  it 'tracks quantity changes and makes a repeated movement idempotent' do
    category = JrcServiceDesk::AssetCategory.create!(account: sd_account, unit: sd_unit, name: 'Acessórios', tracking: 'quantity')
    post path, params: { unit_id: sd_unit.id,
      resource: { resource_kind: 'asset', name: 'Teclado USB', priority: 'normal', asset_category_id: category.id, physical_quantity: 3 } },
               headers: headers.merge('Idempotency-Key' => 'accessories'), as: :json
    expect(response).to have_http_status(:created), response.body
    id = response.parsed_body.dig('resource', 'id')
    2.times do
      post "#{path}/#{id}/stock_movements", params: { unit_id: sd_unit.id, expected_lock_version: 0,
        movement: { direction: 'exit', quantity: 2, reason: 'Entrega de teste' } }, headers: headers.merge('Idempotency-Key' => 'exit'), as: :json
      expect(response).to have_http_status(:ok), response.body
      expect(response.parsed_body.dig('resource', 'physical_quantity')).to eq(1)
    end
    expect(JrcServiceDesk::OperationalResource.find(id).history.pluck('action')).to eq(%w[created stock_moved])
  end
end
