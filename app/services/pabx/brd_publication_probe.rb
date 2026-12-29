# frozen_string_literal: true

# The provider's acknowledgement may describe validation only. A second
# observation is required before marking a publication confirmed.
class Pabx::BrdPublicationProbe < Pabx::BrdCatalog
  include Pabx::BrdPublicationMatch

  include Pabx::BrdRemovalChecks

  def initialize(client, mapping, plan)
    super(mapping)
    @client = client
    @plan = plan
    @fields = plan.fetch('fields')
    @resource = plan.fetch('resource')
    @rows = {}
  end

  def before
    dependencies = @plan['links'].map do |link|
      resource = link.fetch('resource')
      next verified_schedule({ id: link.fetch('external_id'), name: link.fetch('name') }, link['routing_catalog']) if link['routing_catalog']

      item, raw = find!(resource, link.fetch('external_id'))
      changed! unless resource == 'queues' || item[:name] == link.fetch('name')
      verify_technical!(raw, link['verified_technical']) if link['verified_technical']
      changed! if resource == 'audio' && raw['type'] != 'aud'
      evidence = [resource, item, raw['updated_at']]
      evidence << verified_schedule(item) if resource == 'hours' && @resource != 'extensions'
      evidence
    end
    return catalog_removal? ? catalog_removal : extension_removal if @plan['operation'] == 'delete'

    check_dependencies!
    id = @plan['external_id']
    if id
      item, raw = find!(@resource, id)
      row = projection(item, raw)
      changed! unless @resource == 'queues' || @plan['source']['name'] == item[:name]
      @plan['retained'] = Pabx::BrdExtensionGuard.new(raw).retained(@fields) if @resource == 'extensions'
      Pabx::BrdQueueGuard.new(@fields).validate!(raw) if @resource == 'queues'
      check_audio!(row, raw) if @resource == 'audio'
      changed! if @resource == 'numbers' && row[:did] != @plan['number']
      compare_menu!(row) if @resource == 'ivr'
    else
      changed! if rows(@resource).values.any? { |pair| matches_identity?(*pair) }
    end
    # Only the fingerprint is retained. Neither provider payloads nor SIP
    # credentials are sent to the UI or written to the publication ledger.
    JrcContactCenter::ConfigurationRevision.content_token([dependencies, raw, row])
  end

  def after(expected_id)
    return confirmed_removal(expected_id) if @plan['operation'] == 'delete'

    # An alias alone cannot attribute a file to this upload.
    return if @resource == 'audio' && !expected_id

    if expected_id
      item, raw = find!(@resource, expected_id)
    else
      matches = rows(@resource).values.select { |pair| matches_identity?(*pair) }
      return unless matches.one?

      item, raw = matches.first
    end
    row = projection(item, raw)
    return unless matches_identity?(item, raw) && matches_fields?(row, raw)

    row
  end

  def response_id(response)
    verify_tree!(response)
    candidate = response['fila'].is_a?(Hash) ? response['fila']['id'] : response['id']
    return @plan['external_id'] unless candidate

    valid = candidate.to_s.match?(/\A[1-9]\d{0,14}\z/) && (!@plan['external_id'] || candidate.to_s == @plan['external_id'])
    raise Pabx::Error, 'INVALID_RESPONSE' unless valid
    candidate.to_s
  end

  private

  def verify_technical!(raw, technical)
    changed! unless raw['name'].to_s == technical && raw['sigame'].to_s == '0'
  end

  # Updating a menu replaces every key, even if the upstream change predates the review.
  def compare_menu!(row)
    keys = %w[audio_id timeout repeat ddr options]
    changed! unless row.deep_stringify_keys.slice(*keys) == @plan['source'].slice(*keys)
  end

  # Only publish a schedule when the routing API confirms the same scoped
  # identifier and name as the imported operating hours.
  def verified_schedule(item, catalog = 'times')
    group = catalog == 'custom_groups'
    path = group ? 'grupos-customizados' : 'times'
    result = @client.request(:get, "/api/v1/admin/#{path}/#{item.fetch(:id)}")
    validate_schedule_response!(result)
    verify!(result)
    verify_tree!(result)
    changed! unless result['id'].to_s == item[:id] && result[group ? 'name' : 'nome'] == item[:name]

    JrcContactCenter::ConfigurationRevision.content_token(result)
  end

  def validate_schedule_response!(result)
    changed! unless result.is_a?(Hash) && result['error'].blank? && result['errors'].blank?
    changed! if %w[status success].any? { |key| result.key?(key) && Pabx::BrdPages::SUCCESS.exclude?(result[key]) }
  end

  def changed!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end

  def verify_tree!(value)
    case value
    when Array then value.each { |entry| verify_tree!(entry) }
    when Hash
      verify!(value) if value.key?('accountcode')
      value.each_value { |entry| verify_tree!(entry) if entry.is_a?(Hash) || entry.is_a?(Array) }
    end
  end

  def rows(resource)
    @rows[resource] ||= begin
      items, originals = validated_pairs(@client, resource)
      verify_tree!(originals)
      pairs = items.zip(originals).to_h { |item, raw| [item[:id], [item, raw]] }
      resource == 'queues' ? queue_details(pairs) : pairs
    end
  end

  def queue_details(dashboard)
    payload = resource_rows(@client, '/api/v1/admin/filas', 'queues')
    verify_tree!(payload)
    raise Pabx::Error, 'INVALID_RESPONSE' unless payload.is_a?(Array) && payload.all?(Hash)

    records = payload.index_by { |row| row['id'].to_s }
    raise Pabx::Error, 'INVALID_RESPONSE' unless records.size == payload.size && records.keys.all? { |id| id.match?(/\A[1-9]\d{0,14}\z/) }

    records.to_h do |id, raw|
      changed! unless dashboard.key?(id)
      [id, [dashboard.fetch(id).first, raw]]
    end
  end

  def check_dependencies!
    check_menus! if @resource == 'ivr'
    check_trunk! if @resource == 'extensions'
  end

  def check_menus!
    targets = @fields.fetch('opcao').filter_map { |option| option['ura']&.to_s }
    return if targets.empty?

    guard = Pabx::BrdMenuGuard.new(@plan['external_id'])
    guard.validate!(targets) do |id|
      item, raw = find!('ivr', id)
      projection(item, raw).fetch(:options)
    end
  end

  def queue_number(raw)
    raw.fetch('qId', raw['name']).to_s
  end

  def find!(type, id)
    rows(type).fetch(id) { changed! }
  end

  def check_trunk!
    response = @client.request(:get, '/api/v1/admin/ramais/my-trunks')
    verify_tree!(response)
    list = response['troncos'] if response.is_a?(Hash)
    changed! unless list.is_a?(Array) && list.count { |r| r.is_a?(Hash) && r['id'].to_s == @fields['tronco'].to_s } == 1
  end

  def projection(item, raw)
    return item if @resource == 'queues'

    Pabx::BrdDetails.new(@client, method(:verify!)).project(@resource, item, raw)
  end
end
