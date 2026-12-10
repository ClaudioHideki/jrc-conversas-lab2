# frozen_string_literal: true

require 'set'

class JrcServiceDesk::AssetImport < JrcServiceDesk::BaseService
  NATIVE = %w[name description code physical_quantity operational_status asset_tag serial manufacturer model location
              operating_system hostname ip_address mac_address purchase_date warranty_until].freeze
  DETAILS = (NATIVE - %w[name description code physical_quantity operational_status]).freeze
  MAPPING = %w[sheet category_id columns new_fields].freeze

  JRC_SHEETS = {
    'aparelhos celular' => ['Celulares', 'C'], 'notebooks' => ['Notebooks', 'M'],
    'estoque notebook' => ['Notebooks', 'H'], 'cpu' => ['Computadores e CPUs', 'F'],
    'monitores ipad' => [nil, 'G'], 'estoque' => [nil, 'H'], 'headset' => ['Headsets', 'E'],
    'carregador de celular' => ['Carregadores de celular', 'C'], 'notebook monitor cel inativo' => [nil, 'D']
  }.freeze
  JRC_COLUMNS = {
    'imei' => 'serial', 'imei serial' => 'serial', 'sn' => 'serial', 'numero de serie' => 'serial',
    'status' => 'operational_status', 'codigo' => 'code', 'numero de patrimonio' => 'asset_tag',
    'patrimonio' => 'asset_tag', 'fabricante' => 'manufacturer', 'quantidade' => 'physical_quantity',
    'observacao' => 'description', 'observacoes' => 'description', 'obs' => 'description', 'anotacao' => 'description',
    'setor de localizacao' => 'location', 'glpi' => 'custom:glpi_reference', 'setor' => 'custom:department',
    'valor' => 'custom:unit_value', 'valores' => 'custom:unit_value', 'processador' => 'custom:processor',
    'memoria' => 'custom:memory', 'armazenamento' => 'custom:storage', 'fornecedor' => 'custom:supplier'
  }.freeze

  JRC_STATUSES = {
    'em uso' => 'in_use', 'disponivel' => 'available', 'estoque' => 'stock', 'em estoque' => 'stock',
    'reservado' => 'reserved', 'manutencao' => 'maintenance', 'em manutencao' => 'maintenance',
    'defeito' => 'defective', 'com defeito' => 'defective', 'nao localizado' => 'missing', 'roubado' => 'stolen',
    'inativo' => 'inactive', 'inutilizavel' => 'unusable', 'descartado' => 'disposed'
  }.freeze

  def import_jrc(unit_id:, upload:, reconcile: false)
    authorized_unit(unit_id)
    book = JrcServiceDesk::AssetWorkbook.new(upload)
    raise ArgumentError, 'Select the JRC inventory workbook' unless book.jrc_inventory?

    digest = Digest::SHA256.file(upload.tempfile.path).hexdigest
    with_unit(unit_id) do |unit|
      raise Pundit::NotAuthorizedError unless context.administrator?

      mappings, skipped = jrc_mappings(unit, book)
      if reconcile
        reconcile_jrc(unit, book, mappings, digest, skipped)
      else
        import(unit, book, mappings, digest, skipped: skipped, jrc: true)
      end
    end
  end

  def preview(unit_id:, upload:)
    unit = authorized_unit(unit_id)
    book = JrcServiceDesk::AssetWorkbook.new(upload)
    templates = recent_templates(unit)
    { unit_id: unit.id.to_s, digest: Digest::SHA256.file(upload.tempfile.path).hexdigest, excluded: book.excluded,
      sheets: book.inventory_groups.map do |name, sheet|
        { name: name, columns: sheet.fetch(:headers), rows: sheet.fetch(:rows).size,
          suggested_category: sheet[:category], name_column: sheet[:name_column], saved_mapping: templates[template_key(name, sheet)] }
      end }
  end

  def confirm(unit_id:, upload:, digest:, mappings:)
    authorized_unit(unit_id)
    raise ArgumentError, 'Spreadsheet changed since preview' unless Digest::SHA256.file(upload.tempfile.path).hexdigest == digest
    raise ArgumentError, 'Select the worksheets to import' unless mappings.is_a?(Array) && mappings.size.between?(1, 30)

    book = JrcServiceDesk::AssetWorkbook.new(upload)
    with_unit(unit_id) do |unit|
      raise Pundit::NotAuthorizedError unless context.administrator?

      import(unit, book, mappings, digest)
    end
  end

  def review(unit_id:, upload:, digest:, mappings:)
    unit = authorized_unit(unit_id)
    raise ArgumentError, 'Spreadsheet changed since preview' unless Digest::SHA256.file(upload.tempfile.path).hexdigest == digest
    raise ArgumentError, 'Select the worksheets to import' unless mappings.is_a?(Array) && mappings.size.between?(1, 30)

    book = JrcServiceDesk::AssetWorkbook.new(upload)
    rows, skipped, = prepare(unit, book, mappings, digest)
    { unit_id: unit.id.to_s, ready: rows.size, units: rows.sum { |row| row.fetch(:values).fetch('physical_quantity') }, skipped: skipped }
  end

  def batches(unit_id:)
    unit = authorized_unit(unit_id)
    rows = JrcServiceDesk::AssetImportBatch.where(account_id: unit.account_id, unit: unit).order(id: :desc).limit(30)
    { unit_id: unit.id.to_s, items: rows.map { |batch| batch_payload(batch) } }
  end

  def reverse(unit_id:, batch_id:)
    authorized_unit(unit_id)
    with_unit(unit_id) do |unit|
      raise Pundit::NotAuthorizedError unless context.administrator?

      batch = JrcServiceDesk::AssetImportBatch.where(account: context.account, unit: unit).lock.find(JrcServiceDesk::Input.id(batch_id))
      next batch_payload(batch) if batch.reversed_at?

      assets = batch.operational_resources.where(account: context.account, unit: unit).order(:id).lock.to_a
      if assets.empty? || assets.any? { |asset| asset.lock_version != 0 || asset.resource_ticket_links.exists? || asset.asset_files.attached? }
        raise ArgumentError, 'Import has later changes or no equipment to reverse'
      end
      command = JrcServiceDesk::OperationalResourceService.new(user_context: context.to_h)
      assets.each { |asset| command.archive(unit_id: unit.id, resource_id: asset.id, expected_lock_version: 0) }
      batch.update!(reversed_at: Time.current)
      audit_batch(batch, 'reversed')
      batch_payload(batch)
    end
  end

  private

  def authorized_unit(id)
    access = fresh_context!
    raise Pundit::NotAuthorizedError unless access.administrator? && access.capability?(:incidents_manage)

    access.unit_scope.find(JrcServiceDesk::Input.id(id))
  end

  def jrc_mappings(unit, book)
    categories = unit.asset_categories.where(account_id: unit.account_id, active: true).index_by(&:name)
    skipped = []
    mappings = book.inventory_groups.filter_map do |name, sheet|
      source = JrcServiceDesk::AssetWorkbook.normalize(sheet.fetch(:source))
      default_category, default_column = JRC_SHEETS.fetch(source, [])
      category = categories[sheet[:category] || default_category]
      name_column = sheet[:name_column] || default_column
      headers = sheet.fetch(:headers)
      unless category && headers.key?(name_column)
        skipped.concat(sheet.fetch(:rows).map { |row| { sheet: name, row: row.fetch(:number), reason: 'unclassified' } })
        next
      end

      fields = category.field_definitions.select { |field| field['active'] != false && field['importable'] }.pluck('key')
      used = Set.new(['name'])
      columns = headers.to_h do |column, header|
        next [column, 'name'] if column == name_column

        target = JRC_COLUMNS[JrcServiceDesk::AssetWorkbook.normalize(header)]
        target = nil if target&.start_with?('custom:') && !fields.include?(target.delete_prefix('custom:'))
        [column, target && used.add?(target) ? target : nil]
      end
      { 'sheet' => name, 'category_id' => category.id, 'columns' => columns }
    end
    [mappings, skipped]
  end

  def import(unit, book, mappings, digest, skipped: [], jrc: false)
    rows, rejected, categories = prepare(unit, book, mappings, digest, jrc: jrc)
    skipped += rejected
    return { unit_id: unit.id.to_s, imported: 0, skipped: skipped } if jrc && rows.empty?

    command = JrcServiceDesk::OperationalResourceService.new(user_context: context.to_h)
    batch = JrcServiceDesk::AssetImportBatch.create!(account: context.account, unit: unit, digest: digest, filename: book.filename.truncate(255))
    categories.each_value do |category|
      next unless category.field_definitions_changed?

      before = category.field_definitions_in_database
      category.save!
      Audited::Audit.create!(auditable: category, associated: unit, user: context.user, action: 'update',
                             audited_changes: { 'field_definitions' => [before, category.field_definitions] }, request_uuid: SecureRandom.uuid)
    end
    command.create_import_batch(batch: batch, rows: rows)
    groups = book.inventory_groups
    templates = mappings.to_h do |mapping|
      name = mapping.fetch('sheet')
      [template_key(name, groups.fetch(name)), mapping.slice('category_id', 'columns')]
    end
    batch.update!(result: { 'imported' => rows.size, 'skipped' => skipped.size, 'templates' => templates })
    audit_batch(batch, 'confirmed')
    { unit_id: unit.id.to_s, batch_id: batch.id.to_s, imported: rows.size, skipped: skipped }
  end

  def reconcile_jrc(unit, book, mappings, digest, skipped)
    rows, rejected, = prepare(unit, book, mappings, digest, jrc: true, reconcile: true)
    skipped += rejected
    resources = JrcServiceDesk::OperationalResource.where(account_id: unit.account_id, unit: unit, resource_kind: 'asset')
    proposals = rows.group_by do |row|
      status = row.fetch(:values)['operational_status']
      next unless status

      matching_asset(resources, row)
    end
    command = JrcServiceDesk::OperationalResourceService.new(user_context: context.to_h)
    updated = 0
    proposals.each do |asset, matches|
      statuses = matches.map { |row| row.fetch(:values).fetch('operational_status') }.uniq if asset
      reason = if asset.nil?
                 'no_safe_status_match'
               elsif asset.operational_status.present? || asset.state == 'retired'
                 'status_not_changed'
               elsif statuses.size != 1
                 'conflicting_status'
               end
      if reason
        matches.each do |row|
          skipped << row.fetch(:provenance).slice('sheet', 'row').merge('reason' => reason)
        end
        next
      end

      command.update(unit_id: unit.id, resource_id: asset.id, expected_lock_version: asset.lock_version,
                     attributes: { 'operational_status' => statuses.first })
      updated += 1
    end
    { unit_id: unit.id.to_s, imported: 0, updated: updated, skipped: skipped }
  end

  def matching_asset(resources, row)
    values = row.fetch(:values)
    identities = values.slice('code').merge(values.fetch('details').slice('asset_tag', 'serial'))
    matches = resources.where("details -> 'import_origin' ->> 'key' = ?", row.fetch(:key))
    identities.each do |field, value|
      matched = if field == 'code'
                  resources.where('lower(code) = lower(?)', value)
                else
                  resources.where('lower(details ->> ?) = lower(?)', field, value)
                end
      matches = matches.or(matched)
    end
    found = matches.limit(2).to_a
    return unless found.one?

    asset = found.first
    return unless asset.asset_category_id == values.fetch('asset_category_id')

    stored = asset.details.slice('asset_tag', 'serial').merge('code' => asset.code)
    asset if identities.all? { |field, value| stored[field].blank? || stored[field].casecmp?(value) }
  end

  def recent_templates(unit)
    JrcServiceDesk::AssetImportBatch.where(account_id: unit.account_id, unit: unit, reversed_at: nil)
                                       .order(id: :desc).limit(30).pluck(:result).reverse_each.each_with_object({}) do |result, templates|
      templates.merge!(result.fetch('templates', {}))
    end
  end

  def template_key(name, sheet)
    Digest::SHA256.hexdigest(JSON.generate([name, sheet.fetch(:headers).sort]))
  end

  def prepare(unit, book, mappings, digest, jrc: false, reconcile: false)
    resources = JrcServiceDesk::OperationalResource.where(account_id: unit.account_id, unit: unit, resource_kind: 'asset')
    rows = []
    skipped = []
    categories = {}
    seen = Set.new
    groups = book.inventory_groups
    mappings.each do |mapping|
      config = JrcServiceDesk::Input.attributes(mapping, MAPPING)
      sheet = groups.fetch(config.fetch('sheet'))
      id = JrcServiceDesk::Input.id(config.fetch('category_id'))
      category = categories[id] ||= unit.asset_categories.where(account_id: unit.account_id, active: true).find(id)
      extend_category(category, config.fetch('new_fields', []))
      fields = category.field_definitions.reject { |field| field['active'] == false || !field['importable'] }.index_by { |field| field.fetch('key') }
      columns = JrcServiceDesk::Input.attributes(config.fetch('columns'), sheet.fetch(:headers).keys)
      destinations = columns.values.reject(&:blank?)
      raise ArgumentError, 'Every column must be mapped or explicitly ignored' unless columns.keys.sort == sheet.fetch(:headers).keys.sort
      raise ArgumentError, 'Invalid or ambiguous mapping' unless destinations.include?('name') && destinations.uniq == destinations &&
                                                               (destinations - NATIVE - fields.keys.map { |key| "custom:#{key}" }).empty?

      status = jrc_status(sheet.fetch(:source)) if jrc
      sheet.fetch(:rows).each do |row|
        origin = "#{digest}:#{config['sheet']}:#{row.fetch(:number)}:#{category.id}"
        request_key = Digest::SHA256.hexdigest(origin)
        values, problem, identities = candidate(row, columns, fields, category, jrc: jrc, status: reconcile ? nil : status)
        if !problem && !reconcile
          identities.unshift(['source', request_key])
          problem = 'duplicate' if identities.any? { |identity| seen.include?(identity) } || duplicate?(resources, values, request_key)
        end
        if problem
          skipped << { sheet: config['sheet'], row: row.fetch(:number), reason: problem }
          next
        end
        seen.merge(identities)
        provenance = { 'key' => request_key, 'sheet' => sheet.fetch(:source), 'row' => row.fetch(:number),
                       'mapping' => columns.reject { |_column, destination| destination.blank? } }
        rows << { key: request_key, values: values, provenance: provenance }
      end
    end
    [rows, skipped, categories]
  end

  def jrc_status(source)
    normalized = JrcServiceDesk::AssetWorkbook.normalize(source)
    return 'stock' if normalized.start_with?('estoque')
    return 'inactive' if normalized == 'notebook monitor cel inativo'

    nil
  end

  def candidate(row, columns, fields, category, jrc:, status:)
    values = equipment(row, columns, fields, category)
    return [nil, 'incomplete'] unless values

    if jrc
      explicit = values['operational_status']
      values['operational_status'] = explicit ? JRC_STATUSES[JrcServiceDesk::AssetWorkbook.normalize(explicit)] : status
      values.delete('operational_status') unless values['operational_status']
    end

    JrcServiceDesk::OperationalResourceInput.call(values, creating: true)
    JrcServiceDesk::AssetFields.new(category.field_definitions).merge({}, values['custom_values'], creating: true)
    if !values.fetch('physical_quantity').between?(1, 1_000_000) || (category.tracking == 'individual' && values['physical_quantity'] != 1)
      return [nil, 'invalid']
    end
    if values['operational_status'].present? && !JrcServiceDesk::OperationalResource::ASSET_STATUSES.include?(values['operational_status'])
      return [nil, 'invalid']
    end

    identities = values.slice('code').merge(values.fetch('details').slice('asset_tag', 'serial')).map do |field, value|
      [field, value.downcase]
    end

    [values, nil, identities]
  rescue ArgumentError, KeyError
    [nil, 'invalid']
  end

  def batch_payload(batch)
    { id: batch.id.to_s, filename: batch.filename, created_at: batch.created_at.iso8601,
      reversed_at: batch.reversed_at&.iso8601, imported: batch.result.fetch('imported', 0), skipped: batch.result.fetch('skipped', 0) }
  end

  def audit_batch(batch, operation)
    Audited::Audit.create!(auditable: batch, associated: batch.unit, user: context.user, action: 'update',
                           audited_changes: {}, comment: "asset_import_#{operation}", request_uuid: SecureRandom.uuid)
  end

  def extend_category(category, definitions)
    raise ArgumentError unless definitions.is_a?(Array) && definitions.size <= 100
    return if definitions.empty?

    previous = category.field_definitions
    current = previous.index_by { |field| field.fetch('key') }
    added = definitions.reject do |field|
      persisted = current[field.fetch('key')]
      raise ArgumentError, 'The field changed since the import preview' if persisted && persisted != field

      persisted
    end
    return if added.empty?

    category.field_definitions = previous + added
    JrcServiceDesk::AssetFields.new(category.field_definitions).validate!
  end

  def equipment(row, columns, fields, category)
    source = row.fetch(:values)
    values = columns.each_with_object({}) do |(column, destination), result|
      result[destination] = source[column].to_s.strip if destination.present? && source[column].present?
    end
    return if values['name'].blank?

    custom = values.filter_map do |key, value|
      next unless key.start_with?('custom:')

      key = key.delete_prefix('custom:')
      [key, typed(fields.fetch(key).fetch('type'), value)]
    end.to_h
    values.slice('name', 'code', 'description', 'operational_status').merge(
      'priority' => 'normal', 'resource_kind' => 'asset', 'asset_category_id' => category.id, 'custom_values' => custom,
      'physical_quantity' => Integer(values.fetch('physical_quantity', '1'), 10),
      'details' => values.slice(*DETAILS)
    )
  end

  def duplicate?(resources, values, source)
    return true if resources.where("details -> 'import_origin' ->> 'key' = ?", source).exists?
    return true if values['code'].present? && resources.exists?(code: values['code'])

    %w[asset_tag serial].any? do |field|
      value = values.fetch('details')[field]
      value.present? && resources.where('lower(details ->> ?) = lower(?)', field, value).exists?
    end
  end

  def typed(type, value)
    case type
    when 'integer' then Integer(value, 10)
    when 'decimal', 'money'
      normalized = value.delete_prefix('R$').strip
      normalized = normalized.delete('.').tr(',', '.') if normalized.match?(/\A-?\d{1,3}(?:\.\d{3})+,\d+\z/)
      Float(normalized.tr(',', '.'))
    when 'boolean'
      { 'sim' => true, 'true' => true, 'nao' => false, 'false' => false }.fetch(JrcServiceDesk::AssetWorkbook.normalize(value))
    when 'date'
      return (Date.new(1899, 12, 30) + Integer(value, 10)).iso8601 if value.match?(/\A\d{1,6}\z/)

      value.include?('/') ? Date.strptime(value, '%d/%m/%Y').iso8601 : Date.iso8601(value).iso8601
    when 'multi_select' then value.split('|').map(&:strip)
    else value
    end
  end
end
