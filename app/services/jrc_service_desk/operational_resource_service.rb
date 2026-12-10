# frozen_string_literal: true

class JrcServiceDesk::OperationalResourceService < JrcServiceDesk::BaseService
  TRANSITIONS = {
    'change' => { 'requested' => %w[planned cancelled], 'planned' => %w[approved cancelled],
                  'approved' => %w[in_progress cancelled], 'in_progress' => %w[completed cancelled] },
    'asset' => { 'active' => %w[inactive retired], 'inactive' => %w[active retired] }
  }.freeze

  def create(unit_id:, attributes:, idempotency_key:)
    values = JrcServiceDesk::OperationalResourceInput.call(attributes, creating: true)
    with_unit(unit_id) do |unit|
      create_idempotently(unit, values, idempotency_key)
    end
  end

  def create_import_batch(batch:, rows:)
    with_unit(batch.unit_id) do |unit|
      raise Pundit::NotAuthorizedError unless context.administrator? && batch.account_id == unit.account_id

      rows.each do |row|
        values = JrcServiceDesk::OperationalResourceInput.call(row.fetch(:values), creating: true)
        values['details'] = values.fetch('details', {}).merge('import_origin' => row.fetch(:provenance))
        create_idempotently(unit, values, row.fetch(:key), asset_import_batch: batch)
      end
    end
  end
  def update(unit_id:, resource_id:, attributes:, expected_lock_version:)
    values = JrcServiceDesk::OperationalResourceInput.call(attributes, creating: false)
    with_resource(unit_id, resource_id, :update?) do |row, unit|
      verify_version!(row, expected_lock_version)
      raise ArgumentError, 'Terminal resource history is preserved' if %w[completed cancelled retired].include?(row.state)

      verify_transition!(row, values['state']) if values['state'] && values['state'] != row.state

      assign_attributes(row, unit, values)
      next row unless row.changed? || values['ticket_ids']

      row.history += [entry('updated', values)]
      row.save!
      link!(row, values.fetch('ticket_ids', []))
      record_ticket_history(row, 'resource_updated')
      row
    end
  end

  def archive(unit_id:, resource_id:, expected_lock_version:)
    with_resource(unit_id, resource_id, :destroy?) do |row, _unit|
      verify_version!(row, expected_lock_version)
      target = row.resource_kind == 'asset' ? 'retired' : 'cancelled'
      verify_transition!(row, target)
      row.update!(state: target, history: row.history + [entry('archived', 'state' => target)])
      record_ticket_history(row, 'resource_archived')
      row
    end
  end

  def move_stock(unit_id:, resource_id:, attributes:, expected_lock_version:, idempotency_key:)
    values = JrcServiceDesk::Input.attributes(attributes, %w[direction quantity reason])
    direction, quantity, reason = values.values_at('direction', 'quantity', 'reason')
    key = JrcServiceDesk::Input.request_key(idempotency_key)
    raise ArgumentError unless %w[entry exit].include?(direction) && quantity.is_a?(Integer) && quantity.between?(1, 1_000_000) &&
                               reason.is_a?(String) && reason.strip.present? && reason.size <= 400

    with_resource(unit_id, resource_id, :update?) do |row, _unit|
      movement = row.history.find { |event| event['action'] == 'stock_moved' && event['request_key'] == key }
      if movement
        raise JrcServiceDesk::IdempotencyConflict unless movement['attributes'].slice(*values.keys) == values

        next row
      end
      verify_version!(row, expected_lock_version)
      raise ArgumentError, 'Asset does not accept quantity movements' if row.resource_kind != 'asset' || row.state == 'retired' ||
                                                                         !%w[quantity both].include?(row.asset_category&.tracking)

      balance = row.physical_quantity + (direction == 'entry' ? quantity : -quantity)
      change = entry('stock_moved', values.merge('before' => row.physical_quantity, 'after' => balance)).merge('request_key' => key)
      row.update!(physical_quantity: balance, history: row.history + [change])
      row
    end
  end

  def unlink(unit_id:, resource_id:, ticket_id:, expected_lock_version:)
    with_resource(unit_id, resource_id, :update?) do |row, _unit|
      verify_version!(row, expected_lock_version)
      ticket = linked_ticket(row, JrcServiceDesk::Input.id(ticket_id))
      row.resource_ticket_links.active.find_by!(ticket: ticket)
      row.update!(history: row.history + [entry('ticket_unlinked', 'ticket_ids' => [ticket.id.to_s])])
      append_event!(ticket, 'resource_unlinked', 'resource_id' => row.id, 'resource_kind' => row.resource_kind)
      row
    end
  end

  private

  def create_idempotently(unit, values, idempotency_key, asset_import_batch: nil)
    key = JrcServiceDesk::Input.request_key(idempotency_key)
    fingerprint = JrcServiceDesk::CanonicalJson.digest(JrcServiceDesk::RecordedChanges.call(values))
    existing_resource(unit, key, fingerprint) || create_resource(unit, values, key, fingerprint, asset_import_batch: asset_import_batch)
  end

  def existing_resource(unit, key, fingerprint)
    row = JrcServiceDesk::OperationalResource.find_by(account: context.account, unit: unit,
                                                      created_by_membership: actor_membership, idempotency_key: key)
    return unless row

    authorize!(row, :show?)
    raise JrcServiceDesk::IdempotencyConflict unless row.request_fingerprint == fingerprint

    row
  end

  def create_resource(unit, values, key, fingerprint, asset_import_batch:)
    row = JrcServiceDesk::OperationalResource.new(account: context.account, unit: unit,
                                                  created_by_membership: actor_membership, idempotency_key: key, request_fingerprint: fingerprint,
                                                  asset_import_batch: asset_import_batch)
    authorize!(row, :create?)
    initial = values['resource_kind'] == 'asset' ? 'active' : 'requested'
    raise ArgumentError, 'Resources must begin in their native initial state' if values['state'] && values['state'] != initial

    assign_attributes(row, unit, values.merge('state' => initial))
    row.history = [entry('created', values)]
    row.save!
    link!(row, values.fetch('ticket_ids', []))
    row
  end

  def with_resource(unit_id, id, query)
    with_unit(unit_id) do |unit|
      row = JrcServiceDesk::OperationalResource.where(account: context.account, unit: unit).lock.find(JrcServiceDesk::Input.id(id))
      authorize!(row, query)
      yield row, unit
    end
  end

  def assign_attributes(row, unit, values)
    attributes = values.except('owner_account_user_id', 'company_id', 'approval_id', 'ticket_ids', 'custom_values', 'asset_category_id')
    if row.persisted? && values.key?('operational_status') && row.operational_status != values['operational_status']
      allowed = row.asset_category&.status_transitions&.fetch(row.operational_status, nil)
      raise ArgumentError, 'Asset status transition is not allowed' if allowed && !allowed.include?(values['operational_status'])
    end
    assign_inventory(row, unit, values) if (values.keys & %w[asset_category_id custom_values operational_status physical_quantity]).any?
    if row.persisted? && row.resource_kind == 'asset' && attributes.key?('details')
      attributes['details'] = row.details.slice(*JrcServiceDesk::OperationalResourceInput::INVENTORY_DETAILS, 'import_origin').merge(attributes['details'])
    end
    row.assign_attributes(attributes)
    row.owner_membership = assignee(values['owner_account_user_id'], unit) if values.key?('owner_account_user_id')
    row.company = company(values['company_id']) if values.key?('company_id')
    row.approval = approval(values['approval_id'], unit) if values.key?('approval_id')
  end

  def assign_inventory(row, unit, values)
    raise ArgumentError unless (values['resource_kind'] || row.resource_kind) == 'asset'
    if row.persisted? && row.asset_category && values.key?('physical_quantity') && values['physical_quantity'] != row.physical_quantity
      raise ArgumentError, 'Use the stock movement operation to change the asset balance'
    end

    if values.key?('asset_category_id')
      id = values['asset_category_id']
      if id.to_s != row.asset_category_id.to_s
        raise ArgumentError, 'Asset category cannot be changed while it contains values' if row.custom_values.present?

        row.asset_category = unit.asset_categories.where(account_id: context.account.id, active: true).find(JrcServiceDesk::Input.id(id)) if id
        row.asset_category = nil unless id
      end
    end
    return unless values.key?('custom_values') || row.new_record? || row.asset_category_id_changed?

    definitions = row.asset_category&.field_definitions || []
    changes = values.fetch('custom_values', {})
    fields = JrcServiceDesk::AssetFields.new(definitions)
    row.custom_values = fields.merge(row.custom_values, changes, creating: row.new_record? || row.asset_category_id_changed?)
    definitions.each do |field|
      key = field.fetch('key')
      next if changes[key].blank?

      case field['type']
      when 'user_reference' then assignee(changes[key], unit)
      when 'company_reference' then company(changes[key])
      when 'team_reference' then native_team(changes[key])
      when 'unit_reference' then context.unit_scope.find(JrcServiceDesk::Input.id(changes[key]))
      end
    end
  end

  def company(value)
    return unless value

    allowed = context.account.feature_enabled?('jrc_customer_master') &&
              JrcCustomers::DirectoryPolicy.new(context.to_h, :directory).access?
    raise Pundit::NotAuthorizedError unless allowed

    JrcCustomers::Company.where(account_id: context.account.id).find(JrcServiceDesk::Input.id(value))
  end

  def approval(value, unit)
    return unless value

    row = JrcServiceDesk::TicketApproval.where(account_id: context.account.id, unit: unit).find(JrcServiceDesk::Input.id(value))
    authorize!(row, :show?)
    row
  end

  def verify_transition!(row, target)
    allowed = TRANSITIONS.fetch(row.resource_kind).fetch(row.state, [])
    raise ArgumentError, 'Resource transition is not allowed' unless allowed.include?(target)
  end

  def link!(row, values)
    raise ArgumentError, 'Explicit ticket ID list required' unless values.is_a?(Array) && values.size <= 200

    values.map { |id| JrcServiceDesk::Input.id(id) }.uniq.sort.each { |id| link_ticket!(row, id) }
  end

  def link_ticket!(row, id)
    ticket = linked_ticket(row, id)
    return if row.resource_ticket_links.active.exists?(ticket: ticket)

    unless row.resource_ticket_links.exists?(ticket: ticket)
      row.resource_ticket_links.create!(account: context.account, unit: row.unit, ticket: ticket, linked_by_membership: actor_membership)
    end
    append_event!(ticket, 'resource_linked', 'resource_id' => row.id, 'resource_kind' => row.resource_kind)
  end

  def linked_ticket(row, id)
    ticket = JrcServiceDesk::TicketPolicy::Scope.new(context.to_h, JrcServiceDesk::Ticket).resolve.where(unit_id: row.unit_id).lock.find(id)
    authorize!(ticket, :update?)
    ticket
  end

  def entry(action, values)
    { 'action' => action, 'actor_membership_id' => actor_membership.id, 'occurred_at' => Time.current.iso8601(6),
      'attributes' => JrcServiceDesk::RecordedChanges.call(values) }
  end

  def record_ticket_history(row, type)
    visible = JrcServiceDesk::TicketPolicy::Scope.new(context.to_h, JrcServiceDesk::Ticket).resolve
    visible.where(id: row.resource_ticket_links.active.select(:ticket_id)).find_each do |ticket|
      append_event!(ticket, type, 'resource_id' => row.id, 'resource_kind' => row.resource_kind, 'history_index' => row.history.size - 1)
    end
  end
end
