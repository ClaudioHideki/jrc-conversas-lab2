# frozen_string_literal: true

class Api::V1::Accounts::JrcServiceDesk::ResourcesController < Api::V1::Accounts::JrcServiceDesk::OperationsController
  FILTERS = %w[unit_id ticket_id resource_kind state query asset_category_id operational_status custom_filters
               owner_account_user_id company_id manufacturer model location purchase_from purchase_to
               name code asset_tag serial priority inventory_slice].freeze

  def index
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = ::JrcServiceDesk::Input.attributes(query_values, FILTERS + %w[page per_page inventory_facets])
    rows = filtered_resources(values)
    paging = ::JrcServiceDesk::QueryParameters.new(values.slice('page', 'per_page'))
    items = rows.order(updated_at: :desc, id: :desc).offset(paging.offset).limit(paging.per_page)
    facets = if values['resource_kind'] == 'asset' && values['inventory_facets'] == 'true'
               filtered_resources(values.except('state', 'operational_status', 'inventory_slice'))
             else
               rows
             end
    payload = { items: items.map { |row| resource_payload(row) }, summary: resource_summary(rows),
                meta: { page: paging.page, per_page: paging.per_page, total: rows.count } }
    payload[:inventory_summary] = inventory_summary(facets) if values['resource_kind'] == 'asset'
    payload[:inventory_facets_summary] = resource_summary(facets) if values['resource_kind'] == 'asset' && values['inventory_facets'] == 'true'
    render json: base_payload.merge(payload)
  end

  def export
    context = ::JrcServiceDesk::OperationalContext.new(pundit_user)
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = ::JrcServiceDesk::Input.attributes(query_values, FILTERS + %w[file_format template])
    rows = filtered_resources(values)
    raise ArgumentError, 'Export is limited to 10000 resources; narrow the filters' if rows.count > 10_000

    unit = policy_scope(::JrcServiceDesk::Unit).find(::JrcServiceDesk::Input.id(values.fetch('unit_id')))
    inventory = values['resource_kind'] == 'asset' ? ::JrcServiceDesk::OperationalResourceInput::INVENTORY_DETAILS : []
    category = selected_category(values)
    template = values['template'] == 'true'
    raise ArgumentError, 'Select a category for its template' if template && !category

    records = template ? [] : rows.order(:id).to_a
    categories = unit.asset_categories.where(account_id: Current.account.id, id: records.map(&:asset_category_id).compact.uniq).index_by(&:id)
    categories[category.id] = category if category
    spreadsheet = values['file_format'] == 'xlsx'
    export = export_tables(records, categories, category: category, inventory: inventory, template: template, grouped: spreadsheet)
    content = if spreadsheet
                spreadsheet_export(export)
              else
                _, headers, data = export.first
                "\uFEFF#{::JrcServiceDesk::OperationalCsv.generate(headers, data)}"
              end
    metadata = { namespace: 'jrc_sd_resource_export_v1', account_id: Current.account.id, unit_id: unit.id,
                 account_user_id: context.account_user.id, filters: values, count: records.size,
                 sha256: Digest::SHA256.hexdigest(content) }
    Audited::Audit.create!(auditable: unit, associated: unit, user: context.user, action: 'export', audited_changes: {},
                           comment: ::JrcServiceDesk::CanonicalJson.dump(metadata), request_uuid: SecureRandom.uuid)
    if spreadsheet
      send_data content, filename: 'service-desk-equipment.xlsx',
                         type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', disposition: 'attachment'
    else
      send_data content, filename: 'service-desk-resources.csv', type: 'text/csv; charset=utf-8', disposition: 'attachment'
    end
  end

  def show
    raise ArgumentError unless query_values.empty?

    row = scoped_resource
    authorize row, :show?
    render json: base_payload.merge(resource: resource_payload(row))
  end

  def create
    values = body_values(%w[unit_id resource])
    unit = ::JrcServiceDesk::OperationalContext.new(pundit_user).unit_scope.find(::JrcServiceDesk::Input.id(values.fetch('unit_id')))
    authorize ::JrcServiceDesk::OperationalResource.new(account: Current.account, unit: unit), :create?
    row = command.create(unit_id: values.fetch('unit_id'), attributes: values.fetch('resource'),
                         idempotency_key: request.headers['Idempotency-Key'])
    render json: base_payload.merge(applied: true, resource: resource_payload(row)), status: :created
  end

  def update
    values = body_values(%w[unit_id resource expected_lock_version])
    authorize scoped_resource, :update?
    row = command.update(unit_id: values.fetch('unit_id'), resource_id: params[:resource_id],
                         attributes: values.fetch('resource'), expected_lock_version: values.fetch('expected_lock_version'))
    render json: base_payload.merge(applied: true, resource: resource_payload(row))
  end

  def destroy
    values = body_values(%w[unit_id expected_lock_version])
    authorize scoped_resource, :destroy?
    row = command.archive(unit_id: values.fetch('unit_id'), resource_id: params[:resource_id],
                          expected_lock_version: values.fetch('expected_lock_version'))
    render json: base_payload.merge(applied: true, resource: resource_payload(row))
  end

  def link_tickets
    values = body_values(%w[unit_id ticket_ids expected_lock_version])
    authorize scoped_resource, :update?
    row = command.update(unit_id: values.fetch('unit_id'), resource_id: params[:resource_id],
                         attributes: { ticket_ids: values.fetch('ticket_ids') }, expected_lock_version: values.fetch('expected_lock_version'))
    render json: base_payload.merge(applied: true, resource: resource_payload(row))
  end

  def move_stock
    values = body_values(%w[unit_id expected_lock_version movement])
    authorize scoped_resource, :update?
    row = command.move_stock(unit_id: values.fetch('unit_id'), resource_id: params[:resource_id],
                             attributes: values.fetch('movement'), expected_lock_version: values.fetch('expected_lock_version'),
                             idempotency_key: request.headers['Idempotency-Key'])
    render json: base_payload.merge(applied: true, resource: resource_payload(row))
  end

  def unlink_ticket
    values = body_values(%w[unit_id expected_lock_version])
    authorize scoped_resource, :update?
    row = command.unlink(unit_id: values.fetch('unit_id'), resource_id: params[:resource_id], ticket_id: params[:ticket_id],
                         expected_lock_version: values.fetch('expected_lock_version'))
    render json: base_payload.merge(applied: true, resource: resource_payload(row))
  end

  private

  def resource_export_value(value)
    value.is_a?(Array) ? value.join(' | ') : value
  end

  def export_tables(records, categories, category:, inventory:, template:, grouped:)
    if template
      fields = export_fields(category, 'importable')
      headers = %w[name code description serial manufacturer model location asset_tag physical_quantity operational_status] + fields.pluck('key')
      guidance = fields.map do |field|
        [field['key'], field['type'], field['required'] ? 'Sim' : 'Não', field['help'], Array(field['options']).join(' | ')]
      end
      return [['Equipamentos', headers, []], ['Orientações', %w[Campo Tipo Obrigatório Orientação Opções], guidance]]
    end

    if grouped && inventory.present? && !category && categories.present?
      return records.group_by(&:asset_category_id).map do |id, group|
        current = categories[id]
        title = current ? "C#{id} #{current.name}" : 'Sem categoria'
        export_table(title, group, inventory, { id => current })
      end
    end
    [export_table('Equipamentos', records, inventory, categories)]
  end

  def export_fields(category, flag)
    category&.field_definitions.to_a.select { |field| field['active'] != false && field[flag] }
  end

  def export_table(title, records, inventory, categories)
    custom_keys = inventory.present? ? categories.values.flat_map { |item| export_fields(item, 'exportable').pluck('key') }.uniq : []
    headers = %w[id name code serial manufacturer location state priority] + inventory
    headers += %w[category physical_quantity operational_status] + custom_keys if inventory.present?
    data = records.map do |row|
      values = [row.id, row.name, row.code, *row.details.values_at('serial', 'manufacturer', 'location'), row.state, row.priority,
                *row.details.values_at(*inventory)]
      next values if inventory.empty?

      category = categories[row.asset_category_id]
      permitted = export_fields(category, 'exportable').pluck('key')
      values + [category&.name, row.physical_quantity, row.operational_status] +
        custom_keys.map { |key| resource_export_value(row.custom_values[key]) if permitted.include?(key) }
    end
    [title, headers, data]
  end

  def spreadsheet_export(tables)
    package = Axlsx::Package.new
    tables.each do |title, headers, data|
      name = title.gsub(%r{[\\/?*\[\]:']}, '-').first(31)
      package.workbook.add_worksheet(name: name) do |sheet|
        sheet.add_row headers, types: [:string] * headers.size
        data.each { |row| sheet.add_row row, types: [:string] * headers.size, escape_formulas: true }
      end
    end
    package.to_stream.read
  end

  def selected_category(values)
    return unless values['asset_category_id']
    raise ArgumentError unless values['resource_kind'] == 'asset' && values['unit_id']

    context = ::JrcServiceDesk::OperationalContext.new(pundit_user)
    unit = context.unit_scope.find(::JrcServiceDesk::Input.id(values['unit_id']))
    unit.asset_categories.where(account_id: Current.account.id).find(::JrcServiceDesk::Input.id(values['asset_category_id']))
  end

  def resource_summary(rows)
    { total: rows.count, by_state: rows.group(:state).count }
  end

  def inventory_summary(rows)
    active = rows.where.not(state: 'retired')
    {
      physical_units: rows.sum(:physical_quantity),
      without_status: active.where(operational_status: nil).sum(:physical_quantity),
      by_status: active.where.not(operational_status: nil).group(:operational_status).sum(:physical_quantity),
      total_value: active.where("jsonb_typeof(custom_values -> 'unit_value') = 'number'")
                         .sum(Arel.sql("(custom_values ->> 'unit_value')::numeric * physical_quantity")).to_s
    }
  end

  def filtered_resources(values)
    rows = policy_scope(::JrcServiceDesk::OperationalResource)
    if values['unit_id']
      unit = policy_scope(::JrcServiceDesk::Unit).find(::JrcServiceDesk::Input.id(values['unit_id']))
      rows = rows.where(unit: unit)
    end
    if values['ticket_id']
      ticket = policy_scope(::JrcServiceDesk::Ticket).find(::JrcServiceDesk::Input.id(values['ticket_id']))
      authorize ticket, :show?
      rows = rows.where(id: ticket.operational_resource_links.active.select(:operational_resource_id))
    end
    %w[resource_kind state priority].each { |key| rows = rows.where(key => values[key]) if values[key] }
    category = selected_category(values)
    rows = rows.where(asset_category_id: category.id) if category
    if values['operational_status']
      rows = rows.where(resource_kind: 'asset', operational_status: values['operational_status'])
      rows = rows.where.not(state: 'retired') unless values['state'] == 'retired'
    end
    rows = filter_inventory_slice(rows, values['inventory_slice']) if values['inventory_slice']
    if values['owner_account_user_id']
      owner = ::JrcServiceDesk::Input.id(values['owner_account_user_id'])
      memberships = ::JrcServiceDesk::UnitMembership.where(account_id: Current.account.id, account_user_id: owner)
      rows = rows.where(owner_membership_id: memberships.select(:id))
    end
    if values['company_id']
      context = ::JrcServiceDesk::OperationalContext.new(pundit_user)
      raise Pundit::NotAuthorizedError unless context.capability?(:customers_view) &&
                                             JrcCustomers::DirectoryPolicy.new(context.to_h, :directory).access?

      rows = rows.where(company_id: ::JrcServiceDesk::Input.id(values['company_id']))
    end
    %w[name code].each do |key|
      next unless values[key]

      rows = rows.where(rows.klass.arel_table[key].matches(column_pattern(values[key])))
    end
    %w[asset_tag serial manufacturer model location].each do |key|
      value = values[key]
      next unless value
      rows = rows.where('details ->> ? ILIKE ?', key, column_pattern(value))
    end
    rows = rows.where("details->>'purchase_date' >= ?", Date.iso8601(values['purchase_from']).iso8601) if values['purchase_from']
    rows = rows.where("details->>'purchase_date' <= ?", Date.iso8601(values['purchase_to']).iso8601) if values['purchase_to']
    fields = category&.field_definitions.to_a.select { |field| field['active'] != false }
    if values['custom_filters']
      filters = ::JrcServiceDesk::Input.attributes(values['custom_filters'], fields.select { |field| field['filterable'] }.pluck('key'))
      filters.each { |key, value| rows = rows.where('custom_values ->> ? = ?', key, value.to_s) }
    end
    search_resources(rows, values['query'], category ? fields.select { |field| field['searchable'] }.pluck('key') : nil)
  end

  def column_pattern(value)
    raise ArgumentError unless value.is_a?(String) && value.size <= 200

    "%#{ActiveRecord::Base.sanitize_sql_like(value)}%"
  end

  def filter_inventory_slice(rows, slice)
    assets = rows.where(resource_kind: 'asset')
    case slice
    when 'physical_total' then assets.where(physical_quantity: 1..)
    when 'without_status' then assets.where.not(state: 'retired').where(operational_status: nil)
    when 'asset_value' then assets.where.not(state: 'retired').where('physical_quantity > 0').where("jsonb_typeof(custom_values -> 'unit_value') = 'number'")
    else raise ArgumentError, 'Invalid inventory slice'
    end
  end

  def search_resources(rows, query, custom_keys)
    return rows unless query

    raise ArgumentError unless query.is_a?(String) && query.size <= 200

    term = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
    matching = rows.where(
      "name ILIKE :term OR code ILIKE :term OR details->>'serial' ILIKE :term OR details->>'manufacturer' ILIKE :term OR " \
      "details->>'location' ILIKE :term OR details->>'asset_tag' ILIKE :term OR details->>'model' ILIKE :term OR details->>'hostname' ILIKE :term",
      term: term
    )
    return custom_keys.reduce(matching) { |matches, key| matches.or(rows.where('custom_values ->> ? ILIKE ?', key, term)) } if custom_keys

    matching.or(rows.where(<<~SQL.squish, term: term))
      EXISTS (
        SELECT 1 FROM jrc_service_desk_asset_categories category
        CROSS JOIN LATERAL jsonb_array_elements(category.field_definitions) AS fields(definition)
        WHERE category.id = jrc_service_desk_operational_resources.asset_category_id
          AND category.account_id = jrc_service_desk_operational_resources.account_id
          AND category.unit_id = jrc_service_desk_operational_resources.unit_id
          AND fields.definition->>'searchable' = 'true'
          AND COALESCE(fields.definition->>'active', 'true') = 'true'
          AND jrc_service_desk_operational_resources.custom_values->>(fields.definition->>'key') ILIKE :term
      )
    SQL
  end

  def command
    ::JrcServiceDesk::OperationalResourceService.new(user_context: pundit_user)
  end

  def scoped_resource
    policy_scope(::JrcServiceDesk::OperationalResource).find(::JrcServiceDesk::Input.id(params[:resource_id]))
  end

  def resource_payload(row)
    ::JrcServiceDesk::OperationalResourcePresenter.new(context: pundit_user).call(row)
  end
end
