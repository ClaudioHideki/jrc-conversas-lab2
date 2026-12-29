# frozen_string_literal: true

# Account-wide inventory, one owning unit per source record. Always re-read
# outside the transaction, then validate the complete selection under lock.
class JrcContactCenter::PabxCatalogSync < JrcContactCenter::PabxCatalog
  PRIVATE_DETAILS = %w[did route_ref route_code description trunk area bloqfixo bloqcel bloqinterno caller_hint recording forwarding].freeze

  def call(unit_id: nil, page: nil, selection: nil, include_routing: false, display_did: false)
    raise ActiveRecord::RecordNotFound unless JrcContactCenter::PabxEntry::RESOURCES.include?(@resource)

    access = authorize!
    return { state: 'disabled' } unless enabled?

    integration = @account.telephony_integration
    return { state: 'unconfigured' } unless integration

    prepare_source!(integration)
    @display_did = display_did
    return local(access, unit_id) unless page

    bind_unit(access, unit_id)
    return apply_selection(unit_id, remote_catalog(integration, page, false), selection) if selection

    catalog = remote_catalog(integration, page, include_routing)

    AccountUser.uncached { review_current(unit_id, catalog) }
  rescue Pabx::Error => e
    state = { 'CONFIGURATION_MISSING' => 'unconfigured', 'TENANT_MISMATCH' => 'mismatch',
              'INVALID_SCOPE_MAPPING' => 'mismatch', 'INVALID_RESPONSE' => 'invalid' }.fetch(e.code, 'unavailable')
    { state: state }
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    conflict!
  end

  private

  def remote_catalog(integration, page, include_routing)
    excluded = entries.where.not(unit_id: @unit.id).pluck(:external_id).to_set
    options = { page: page, excluded: excluded }
    options[:include_routing] = true if include_routing
    Pabx::BrdInventory.new(@account).catalog(@resource, integration, **options)
  end

  def apply_selection(unit_id, catalog, selection)
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      refresh!(unit_id, lock: true)
      save!(catalog, selection)
    end
  end

  def review_current(unit_id, catalog)
    refresh!(unit_id)
    result = review(catalog)
    result[:directories] = route_status(catalog[:directories]) if catalog[:directories]
    result
  end

  def prepare_source!(integration)
    settings = Pabx::Settings.new(integration)
    settings.validate!
    raise Pabx::Error, 'CONFIGURATION_MISSING' unless settings.enabled? && settings.configured? && settings.data.fetch('base_url').start_with?('https://')

    @identity = identity(integration)
    @origin = Digest::SHA256.hexdigest([@account.id, integration.id, settings.data.fetch('base_url').delete_suffix('/'),
                                        settings.data.fetch('expected_tenant'), Pabx::ScopeMapping.new(integration).accountcode].to_json)
  end

  def entries
    JrcContactCenter::PabxEntry.where(account: @account, origin: @origin, resource: @resource)
  end

  def active_units(access)
    access.units.where(account_id: @account.id, status: 'active')
  end

  def bind_unit(access, id, lock: false)
    @unit = active_units(access).lock(lock).find(id)
    @scope = JrcContactCenter::ConfigurationAuditSnapshot.capture(@unit).fetch('scope')
  end

  def refresh!(id, lock: false)
    scope = @scope
    bind_unit(authorize_current!(lock: lock), id, lock: lock)
    conflict! unless scope == @scope
  end

  def local(access, id)
    units = active_units(access).order(:name, :id).pluck(:id, :name).map { |key, name| { id: key, name: name } }
    return { state: 'ok', units: units, items: [] } unless id

    bind_unit(access, id)
    rows = entries.where(unit_id: id, scope_snapshot: @scope).order(:external_id).map { |entry| describe(entry) }
    result = { state: 'ok', units: units, unit_id: id, items: rows }
    result[:routing] = routing(access) if @resource == 'ivr'
    result
  end

  # Only resolve references within this unit and the current provider origin.
  def routing(access)
    sources = JrcContactCenter::PabxEntry.where(account: @account, origin: @origin, unit: @unit, scope_snapshot: @scope)
    nodes = sources.where(resource: %w[numbers extensions audio]).order(:id).map { |entry| routing_node(entry) }
    access.queues.where(account: @account, unit: @unit, service_kind: 'voice', status: 'active').find_each do |queue|
      ref = queue.external_ref.to_s[/\Abrd:queue:([1-9]\d{0,14})\z/, 1]
      nodes << { resource: 'queues', id: ref, name: queue.name } if ref
    end
    nodes
  end

  def routing_node(entry)
    value = JSON.parse(entry.content)
    node = { id: entry.external_id, name: value.fetch('name'), resource: entry.resource }
    if entry.resource == 'numbers' && !value['unconfirmed']
      node[:redirect] = value['route_code']
      node[:target] = value['route_ref']
    end
    node
  end

  def describe(entry)
    visible_fields(JSON.parse(entry.content).symbolize_keys).stringify_keys.merge('saved_at' => entry.updated_at.iso8601)
  end

  def visible_fields(row, directories = nil)
    fields = row.except(*PRIVATE_DETAILS.map(&:to_sym))
    return fields unless @display_did && @resource == 'numbers'

    fields.merge(JrcContactCenter::PabxNumberDisplay.fields(row, directories))
  end

  def conflicts?(entry)
    entry && (entry.unit_id != @unit.id || entry.scope_snapshot != @scope)
  end

  def review(catalog)
    records = entries.index_by(&:external_id)
    items = catalog[:rows].filter_map { |row| review_item(row, records[row[:id]], catalog[:directories]) }
    ids = catalog[:ids].to_set
    missing = records.values.reject { |entry| conflicts?(entry) || ids.include?(entry.external_id) }
    { state: 'ok', items: items, unit_id: @unit.id, pages: catalog[:pages],
      observed_at: Time.current.iso8601, missing: missing.map { |entry| describe(entry) } }
  end

  def review_item(row, entry, directories)
    return if conflicts?(entry)

    state = status(entry, row)
    detail = visible_fields(row, directories).merge(status: state, local: entry && describe(entry))
    detail[:revision] = revision(row, entry) if state != 'same' && allowed?(entry)
    detail
  end

  # Matching a read-only directory never grants permission to publish a route.
  def route_status(directories)
    rule = routing_rule
    directories.each do |type, directory|
      allowed = Array(rule[type]).select { |item| item.is_a?(Hash) && item['id'].is_a?(Integer) }.group_by { |item| item['id'].to_s }
      directory[:items].each do |row|
        matches = allowed.fetch(row[:id], [])
        row[:configured] = matches.one? && matches.first['name'] == row[:name]
      end
    end
  end

  def routing_rule
    JrcContactCenter::PabxPublicationScope.new(@account.telephony_integration, @resource).for_unit(@unit) || {}
  rescue Pundit::NotAuthorizedError
    {}
  end

  def status(entry, row)
    return 'new' unless entry

    entry.content == row.to_json ? 'same' : 'changed'
  end

  def allowed?(entry)
    action = entry ? 'edit' : 'create'
    %w[pabx call_center].none? { |name| JrcContactCenter::ModuleAccess.blocked?(@member, name, action) }
  end

  def revision(row, entry)
    @key ||= Rails.application.key_generator.generate_key('jrc/pabx/catalog/v1', 32)
    material = [@identity, @member.id, @origin, @resource, @scope, @unit.updated_at, row, entry&.id, entry&.updated_at, entry&.content]
    OpenSSL::HMAC.hexdigest('SHA256', @key, JrcContactCenter::ConfigurationRevision.content_token(material))
  end

  def save!(catalog, selection)
    remote = catalog[:rows].index_by { |row| row[:id] }
    current = entries.where(external_id: selection.keys).order(:external_id).lock.index_by(&:external_id)
    selection.each do |id, expected|
      entry = current[id]
      row = remote[id]
      conflict! if !row || conflicts?(entry) || status(entry, row) == 'same'
      raise Pundit::NotAuthorizedError unless allowed?(entry)

      JrcContactCenter::ConfigurationRevision.check_token!(revision(row, entry), expected)
      entry ||= entries.new(external_id: id, unit: @unit, scope_snapshot: @scope)
      entry.update!(content: row.to_json)
    end
    { state: 'saved', unit_id: @unit.id, count: selection.size, provider_applied: false }
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end
end
