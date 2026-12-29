# frozen_string_literal: true

# All selectable identifiers are local records, never untrusted provider IDs.
class JrcContactCenter::PabxPublicationOptions
  attr_reader :unit, :rule

  def initialize(context:, unit:, origin:, scope:, rule:, access:)
    @context = context
    @unit = unit
    @origin = origin
    @scope = scope
    @rule = rule
    @access = access
    @account = context.fetch(:account)
  end

  def entries(resource)
    JrcContactCenter::PabxEntry.where(account: @account, unit: unit, origin: @origin, resource: resource, scope_snapshot: @scope)
  end

  def queues
    @access.queues.where(account: @account, unit: unit, service_kind: 'voice')
  end

  def queue_ref(queue)
    match = /\Abrd:queue:([1-9]\d{0,14})\z/.match(queue.external_ref.to_s)
    return unless match && Array(rule['queues']).map(&:to_s).include?(match[1])

    match[1]
  end

  def option(resource, id, routing: false)
    raise ActiveRecord::RecordNotFound unless id.to_s.match?(/\A[1-9]\d{0,17}\z/)

    return routing_option(resource, id) if resource == 'custom' || (routing && resource == 'hours' && rule.key?('times'))
    return queue_option(id) if resource == 'queues'

    record = entries(resource).find(id)
    JSON.parse(record.content).except('did').merge('id' => record.id, 'external_id' => record.external_id,
                                                  'revision' => JrcContactCenter::ConfigurationRevision.token(record))
  end

  def media(id)
    asset = library.catalog_assets.where(unit_id: unit.id).find(library.identifier!(id))
    version = asset.latest_version
    raise ActiveRecord::RecordNotFound unless playable?(version)

    version
  end

  def choices(resource, display_did: false)
    types = related_types(resource)
    deletion = deletion_allowed?(resource)
    result = (types + [resource]).uniq.index_with do |type|
      records(type, deletion: deletion && type == resource, display_did: display_did && type == resource)
    end
    decorate_choices(resource, result)
    result
  end

  def technical_number(number)
    raise Pabx::Error, 'INVALID_REQUEST' unless number.to_s.match?(/\A[0-9]{3,4}\z/)

    Pabx::Settings.new(@account.telephony_integration).identity(number.to_s)
  end

  def category_ids
    Array(rule['audio_categories']).select { |id| id.is_a?(Integer) && id.positive? }.map(&:to_s)
  end

  private

  def routing_option(resource, id)
    row = routing_options(resource).find { |item| item['id'].to_s == id.to_s }
    raise ActiveRecord::RecordNotFound unless row

    row
  end

  def queue_option(id)
    queue = queues.find(id)
    remote = queue_ref(queue)
    raise ActiveRecord::RecordNotFound unless remote || queue.external_ref.blank?

    { 'id' => queue.id, 'name' => queue.name, 'external_id' => remote, 'revision' => JrcContactCenter::ConfigurationRevision.token(queue) }
  end

  def related_types(resource)
    case resource
    when 'numbers', 'ivr' then %w[extensions queues audio ivr hours]
    when 'queues' then %w[extensions audio queues]
    when 'extensions' then %w[queues]
    else []
    end
  end

  def decorate_choices(resource, result)
    if resource == 'extensions'
      extension_choices(result)
    else
      result['extensions']&.map! { |item| item.slice('id', 'external_id', 'name', 'label') }
    end
    decorate_routes(resource, result)
  end

  def decorate_routes(resource, result)
    result['hours'] = routing_options('hours') if %w[numbers ivr].include?(resource) && rule.key?('times')
    result['custom'] = routing_options('custom') if resource == 'numbers'
    result['categories'] = category_ids if %w[queues audio].include?(resource)
    number_routes(result) if resource == 'numbers'
    result['media'] = media_options if resource == 'audio'
  end

  def extension_choices(result)
    result['shifts'] = entries('hours').map { |row| { id: row.id, name: JSON.parse(row.content).fetch('name') } }
    result['trunks'] = Array(rule['trunks']).select { |id| id.is_a?(Integer) && id.positive? }
    settings = Pabx::Settings.new(@account.telephony_integration)
    result['extensions'].each do |row|
      row.delete('trunk') unless result['trunks'].map(&:to_s).include?(row['trunk'])
      row['technical'] = settings.identity(row['name']) if row['name'].match?(/\A[0-9]{3,4}\z/)
    end
  end

  def valid_route?(row)
    row.is_a?(Hash) && row['id'].is_a?(Integer) && row['id'].positive? && row['name'].is_a?(String) && row['name'].present?
  end

  def routing_options(type)
    key = type == 'hours' ? 'times' : 'custom_groups'
    Array(rule[key]).filter_map do |row|
      next unless valid_route?(row)

      { 'id' => row['id'], 'name' => row['name'], 'external_id' => row['id'].to_s, 'routing_catalog' => key }
    end
  end

  # Resolve the remote reference only among the destinations already allowed
  # in this account and unit. Keep the original DID in the encrypted entry.
  def number_routes(result)
    types = { 'Q' => 'queues', 'R' => 'extensions', 'A' => 'audio', 'U' => 'ivr', 'T' => 'hours', 'P' => 'custom' }
    destinations = types.values.index_with { |type| route_index(result.fetch(type)) }
    result.fetch('numbers').each do |row|
      ref = row.delete('route_ref')
      type = types[row.delete('route_code')]
      matches = destinations.dig(type, ref)
      next unless matches&.one?

      target = matches.first
      next if type == 'audio' && target['kind'] != 'aud'

      row['destination'] = type
      row['target'] = target[:id] || target['id']
    end
  end

  def route_index(rows)
    rows.select { |item| item[:external_id] || item['external_id'] }
        .group_by { |item| (item[:external_id] || item['external_id']).to_s }
  end

  def library
    @library ||= JrcContactCenter::AudioLibraryAccess.new(context: @context)
  end

  def playable?(version)
    return false unless version && version.account_id == @account.id && version.unit_id == unit.id
    return false unless %w[audio/mpeg audio/wav].include?(version.content_type) && version.byte_size.between?(1, 20.megabytes)

    inspected?(version)
  end

  def inspected?(version)
    inspection = version.latest_inspection
    inspection&.ready? && inspection.expected_sha256 == version.sha256 && inspection.unit_id == unit.id &&
      inspection.account_id == @account.id && inspection.audio_version_id == version.id
  end

  def media_options
    library.catalog_assets.where(unit_id: unit.id).order(:id).filter_map do |asset|
      version = asset.latest_version
      { id: asset.id, name: asset.name, version: version.number } if playable?(version)
    end
  end

  def deletion_allowed?(resource)
    return false unless %w[ivr numbers].include?(resource)

    %w[call_center pabx].none? do |area|
      JrcContactCenter::ModuleAccess.blocked?(@context.fetch(:account_user), area, 'delete')
    end
  end

  def queue_records
    queues.order(:name, :id).filter_map do |queue|
      ref = queue_ref(queue)
      { id: queue.id, name: queue.name, external_id: ref } if ref || queue.external_ref.blank?
    end
  end

  def records(type, deletion:, display_did:)
    return queue_records if type == 'queues'

    entries(type).order(:id).map do |record|
      row = JSON.parse(record.content).merge('id' => record.id, 'external_id' => record.external_id)
      did = row.delete('did')
      row['name'] = JrcContactCenter::PabxNumberDisplay.label(did, row['name']) if display_did && type == 'numbers'
      row['catalog_revision'] = JrcContactCenter::ConfigurationRevision.token(record) if deletion && row['deletable'] != false
      row
    end
  end
end
