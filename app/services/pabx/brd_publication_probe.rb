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
      [resource, item, raw['updated_at']]
    end
    if @plan['operation'] == 'delete'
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
    check_trunk! if @resource == 'extensions'
    id = @plan['external_id']
    if id
      item, raw = find!(@resource, id)
      row = projection(item, raw)
      changed! unless @resource == 'queues' || @plan['source']['name'] == item[:name]
      changed! if @resource == 'queues' && queue_number(raw) != @fields['qId']
      if @resource == 'queues' && raw.key?('membros')
        members = raw['membros'].map { |member| member.dig('ramal', 'id').to_s }
        changed! unless members.all? { |ref| @fields['selectto'].map(&:to_s).include?(ref) }
        changed! if raw.slice('timeout', 'wrapuptime', 'weight', 'redirto').values.any?(&:present?)
      end
      changed! if @resource == 'audio' && row[:kind] != @plan['kind']
      changed! if @resource == 'numbers' && row[:did] != @plan['number']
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
    when 'ivr' then same_menu?(row, raw)
    when 'audio' then true
    end
  end

  def same_queue?(raw)
    raw['selectto'].is_a?(Array) && raw['selectto'].map(&:to_s) == @fields['selectto'].map(&:to_s) &&
      same_fields?(raw, %w[qId selectto])
  end

  def matching_number?(row, raw)
    return same_fields?(raw) unless raw.key?('forward_alias')

    @fields['did_destino'] == 'R' && row[:route_code] == 'R' && row[:route_ref] == @fields['ramais'].to_s &&
      same_fields?(raw, %w[did_destino ramais])
  end

  def same_fields?(raw, skip = [])
    @fields.except(*skip).all? { |key, value| raw.key?(key) && raw[key].to_s == value.to_s }
  end

  def same_menu?(row, raw)
    return false if row[:options].any? { |route| route[:unconfirmed] }
    return false unless row[:audio_id] == @fields['audio'].to_s && row[:timeout] == @fields['timeout'].to_s &&
                        row[:repeat] == @fields['repeticao'].to_s && row[:ddr] == @fields['ddr'].to_s

    options = raw.fetch('opcoes', [])
    options.size == @fields['opcao'].size && @fields['opcao'].all? do |expected|
      option = options.find { |o| o['opcao'].to_s == expected['op'].to_s && o['redir'] == expected['redir'] }
      next false unless option
      next option['forward_num'] == 'hangup' if expected['redir'] == 'F'

      option.dig('destino', 'id').to_s == expected.except('op', 'redir').values.first.to_s
    end
  end

  def periods
    { '' => @fields['semana'].join(','), '_saturday' => @fields['sabado'], '_sunday' => @fields['domingo'] }.filter_map do |suffix, days|
      next if days.blank?

      { days: days, start: @fields.fetch("hour_ini#{suffix}") + ':00', end: @fields.fetch("hour_fin#{suffix}") + ':00' }
    end
  end
end
