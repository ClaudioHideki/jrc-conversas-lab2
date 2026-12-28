# frozen_string_literal: true

# The provider's acknowledgement may describe validation only. A second
# observation is required before marking a publication confirmed.
class Pabx::BrdPublicationProbe < Pabx::BrdCatalog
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
      item, raw = find!(resource, link.fetch('external_id'))
      changed! unless resource == 'queues' || item[:name] == link.fetch('name')
      changed! if resource == 'audio' && raw['type'] != 'aud'
      evidence = [resource, item, raw['updated_at']]
      evidence << verified_schedule(item) if resource == 'hours'
      evidence
    end
    if @plan['operation'] == 'delete'
      return catalog_removal if %w[numbers ivr].include?(@resource)

      item, raw = find!('extensions', @plan.fetch('external_id'))
      number = @plan.fetch('source').fetch('name')
      sip = @plan.fetch('sip_number')
      changed! unless item[:name] == number
      ambiguous = rows('extensions').any? do |id, (other, data)|
        id != item[:id] && (other[:name] == number || data['name'].to_s == sip)
      end
      changed! if ambiguous
      return JrcContactCenter::ConfigurationRevision.content_token([item, raw])
    end
    check_dependencies!
    id = @plan['external_id']
    if id
      item, raw = find!(@resource, id)
      row = projection(item, raw)
      changed! unless @resource == 'queues' || @plan['source']['name'] == item[:name]
      Pabx::BrdQueueGuard.new(@fields).validate!(raw) if @resource == 'queues'
      changed! if @resource == 'audio' && row[:kind] != @plan['kind']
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
    if @plan['operation'] == 'delete'
      return unless expected_id == @plan.fetch('external_id')
      if %w[numbers ivr].include?(@resource)
        return if catalog_record_present?(expected_id)

        return { id: expected_id }
      end
      present = rows('extensions').any? do |id, (item, raw)|
        id == expected_id || item[:name] == @plan['source']['name'] || raw['name'].to_s == @plan['sip_number']
      end

      return if present

      return { id: expected_id }
    end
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

  def catalog_record_present?(expected_id)
    rows(@resource).any? do |id, (item, raw)|
      next true if id == expected_id.to_s
      next item[:name] == @plan['source']['name'] if @resource == 'ivr'

      projection(item, raw)[:did] == @plan.fetch('number')
    end
  end

  def catalog_removal
    item, raw = find!(@resource, @plan.fetch('external_id'))
    verify!(raw)
    row = projection(item, raw)
    changed! if row[:deletable] == false || row[:name] != @plan['source']['name']
    if @resource == 'numbers'
      changed! unless row[:did] == @plan.fetch('number')
    else
      compare_menu!(row)
    end
    JrcContactCenter::ConfigurationRevision.content_token([row, raw])
  end

  # Updating a menu replaces every key, even if the upstream change predates the review.
  def compare_menu!(row)
    keys = %w[audio_id timeout repeat ddr options]
    changed! unless row.deep_stringify_keys.slice(*keys) == @plan['source'].slice(*keys)
  end

  # Only publish a schedule when the routing API confirms the same scoped
  # identifier and name as the imported operating hours.
  def verified_schedule(item)
    result = @client.request(:get, "/api/v1/admin/times/#{item.fetch(:id)}")
    changed! unless result.is_a?(Hash) && result['error'].blank? && result['errors'].blank?
    changed! if %w[status success].any? { |key| result.key?(key) && !Pabx::BrdPages::SUCCESS.include?(result[key]) }
    verify!(result)
    verify_tree!(result)
    changed! unless result['id'].to_s == item[:id] && result['nome'] == item[:name]

    JrcContactCenter::ConfigurationRevision.content_token(result)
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

  def matches_identity?(item, raw)
    case @resource
    when 'numbers' then item[:id] == @plan['external_id']
    when 'extensions' then item[:name] == @fields['ramal']
    when 'queues' then queue_number(raw) == @fields['qId']
    when 'ivr' then item[:name] == @fields['descricao']
    when 'audio' then item[:name] == @fields['alias'] && raw['type'] == @plan['kind']
    when 'hours' then item[:name] == @fields['nome']
    end
  end

  def matches_fields?(row, raw)
    case @resource
    when 'numbers' then !row[:unconfirmed] && row[:did] == @plan['number'] && matching_number?(row, raw)
    when 'extensions' then same_fields?(raw, ['ramal'])
    when 'queues' then same_queue?(raw)
    when 'hours' then row[:periods] == periods
    when 'ivr' then Pabx::BrdMenuGuard.new(@plan['external_id']).matches?(@fields, row, raw)
    when 'audio' then true
    end
  end

  def same_queue?(raw)
    raw['selectto'].is_a?(Array) && raw['selectto'].map(&:to_s) == @fields['selectto'].map(&:to_s) &&
      same_fields?(raw, %w[qId selectto])
  end

  def matching_number?(row, raw)
    return same_fields?(raw) unless raw.key?('forward_alias')

    code = @fields['did_destino']
    target = { 'R' => 'ramais', 'U' => 'uras', 'T' => 'times', 'Q' => 'filas', 'A' => 'audios' }.fetch(code)
    row[:route_code] == code && row[:route_ref] == @fields[target].to_s && same_fields?(raw, ['did_destino', target])
  end

  def same_fields?(raw, skip = [])
    @fields.except(*skip).all? { |key, value| raw.key?(key) && raw[key].to_s == value.to_s }
  end

  def periods
    { '' => @fields['semana'].join(','), '_saturday' => @fields['sabado'], '_sunday' => @fields['domingo'] }.filter_map do |suffix, days|
      next if days.blank?

      { days: days, start: @fields.fetch("hour_ini#{suffix}") + ':00', end: @fields.fetch("hour_fin#{suffix}") + ':00' }
    end
  end
end
