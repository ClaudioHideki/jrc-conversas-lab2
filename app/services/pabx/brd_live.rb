# frozen_string_literal: true

# Only a sanitized snapshot is shared. User, unit and team associations are
# resolved locally on every request, after account-wide authorization.
class Pabx::BrdLive < Pabx::BrdCatalog
  def initialize(integration)
    super(Pabx::ScopeMapping.new(integration))
    @integration = integration
    @account = integration.account
    @settings = Pabx::Settings.new(integration)
  end

  def call
    @settings.validate!
    raise Pabx::Error, 'FORBIDDEN' unless ENV.fetch('JRC_BRD_READ_ACCOUNT_ID', '') == @account.id.to_s
    raise Pabx::Error, 'INVALID_ORIGIN' unless @settings.data['base_url'].to_s.start_with?('https://')
    key = "brd/live/v2/#{@account.id}/#{@integration.id}/#{@settings.fingerprint}"
    snapshot = Rails.cache.read(key)
    unless snapshot
      # A short negative cache avoids a burst of retries after failure.
      snapshot = refresh(key)
    end
    link(snapshot.deep_dup)
  end

  def read_snapshot
    Pabx::BrdInventory.new(@account).with_catalog(@integration) do |client, _, dashboard|
      items, records = validated_pairs(client, 'extensions')
      queues = resource_rows(client, '/api/v1/admin/filas', 'queues').map { |raw| queue(raw) }
      roster = live_rows(items, records, dashboard)
      summary = dashboard['summary'] || {}
      raise Pabx::Error, 'INVALID_RESPONSE' unless summary.is_a?(Hash)

      { status: 'ok', observed_at: Time.current.iso8601, agents: roster, queues: queues,
        additional: (@states.keys - roster.pluck(:technical)).size,
        generated_at: generation_time(dashboard['generatedAt']),
        calls_count: collection_count(dashboard['calls']), legs_count: collection_count(dashboard['legs']),
        active_calls_available: @active.present? || dashboard['extensionsInCall'] == [],
        simultaneous: count(summary['totalCalls']), established: count(summary['establishedCalls']),
        channels: count(summary['totalChannels']), waiting_calls: waiting(client, queues) }
    end
  end

  private

  def refresh(key)
    lease = "#{key}/poll"
    raise Pabx::Error, 'UNAVAILABLE' unless Rails.cache.write(lease, true, unless_exist: true, expires_in: 90.seconds)

    snapshot = read_snapshot
    Rails.cache.write(key, snapshot, expires_in: 10.seconds)
    Rails.cache.delete(lease)
    snapshot
  rescue Pabx::Error => e
    Rails.cache.write(lease, true, expires_in: 10.seconds) unless e.code == 'UNAVAILABLE'
    raise
  end

  def count(value)
    value if value.is_a?(Integer) && value >= 0
  end

  def generation_time(value)
    value = value['date'] if value.is_a?(Hash)
    return unless value.is_a?(String) && value.size <= 40 && /(?:Z|[+-][0-9]{2}:[0-9]{2})\z/.match?(value)

    Time.iso8601(value).utc.iso8601
  rescue ArgumentError
    nil
  end

  def collection_count(entries)
    return unless entries.is_a?(Array) && entries.all?(Hash)

    entries.each { |entry| verify!(entry) if entry.key?('accountcode') }
    entries.size
  end

  def flag(value)
    return true if [1, '1', 'Y', 'yes', true].include?(value)
    return false if [0, '0', 'N', 'no', false].include?(value)

    nil
  end

  def waiting(client, queues)
    Pabx::Provider.waiting_calls(client, @mapping, queues.pluck(:id).map(&:to_i))
  rescue Pabx::Error
    nil
  end

  def queue(raw)
    code = raw['name'].to_s
    raise Pabx::Error, 'INVALID_RESPONSE' unless valid_name?(code)

    { id: raw['id'].to_s, name: code, number: digits(raw['qId']),
      strategy: raw['strategy'].presence_in(%w[rrmemory linear random ringall]),
      members: raw['membros']&.map { |row| participant(row, code) } }
  end

  def digits(value)
    value.to_s if value.to_s.match?(/\A\d{1,20}\z/)
  end

  def participant(row, code)
    raise Pabx::Error, 'INVALID_RESPONSE' if row['queue_name'] && row['queue_name'].to_s != code

    { ref: digits(row.dig('ramal', 'id')), technical: digits(row.dig('ramal', 'name')),
      penalty: digits(row['penalty']), paused: flag(row['paused']) }
  end

  def identifiers(list)
    return unless list.is_a?(Array)

    list.filter_map do |item|
      if item.is_a?(Hash)
        verify!(item) if item.key?('accountcode')
        item = item['extension'] || item['name'] || item['ramal']
      end
      digits(item.to_s.sub(%r{\A(?:PJSIP|SIP)/}, ''))
    end.to_set
  end

  def live_rows(items, records, dashboard)
    @states = dashboard.fetch('statusMap', {})
    raise Pabx::Error, 'INVALID_RESPONSE' unless @states.is_a?(Hash)

    @active = identifiers(dashboard['extensionsInCall'])
    @busy = identifiers(dashboard['busyExtensions'])
    extras = dashboard['extensions']
    @states = extras.merge(@states) if extras.is_a?(Hash)
    @states.each_value { |entry| verify!(entry) if entry.is_a?(Hash) && entry.key?('accountcode') }
    @states = grouped_states(dashboard['extension_byState']).merge(@states)
    items.zip(records).map do |item, row|
      tech = digits(row['name'])
      internal = @mapping.extension_number(tech)
      label = row['alias_name']
      { id: item[:id], technical: tech, extension: internal || tech || '—', internal: internal,
        name: valid_name?(label) ? label : item[:name], state: state_for(tech), web: flag(row['web']),
        recording: flag(row['gravacao']), enabled: flag(row['ativo']), registered: flag(row['register']), queues: [] }
    end
  end

  # Some dashboards provide only totals per state. Never assign a total to an extension.
  def grouped_states(groups)
    result = {}
    return result unless groups.is_a?(Hash)

    groups.each do |state, list|
      next unless Pabx::MonitorSnapshot::STATES.key?(state)

      identifiers(list)&.each { |id| result[id] = result.key?(id) ? nil : state }
    end
    result
  end

  def state_for(tech)
    return 'unknown' unless tech

    entry = @states[tech]
    if entry.is_a?(Hash)
      verify!(entry) if entry.key?('accountcode')
      entry = entry['status'] || entry['state']
    end
    return 'in_call' if @active&.include?(tech)
    return 'busy' if @busy&.include?(tech) && [nil, 'FREE'].include?(entry)

    Pabx::MonitorSnapshot::STATES.fetch(entry, 'unknown')
  end

  def units
    origin = Digest::SHA256.hexdigest([@account.id, @integration.id, @settings.data.fetch('base_url').delete_suffix('/'),
                                       @settings.data.fetch('expected_tenant'), @mapping.accountcode].to_json)
    entries = JrcContactCenter::PabxEntry.where(account: @account, resource: 'extensions', origin: origin)
    entries.includes(:unit).each_with_object({}) do |entry, result|
      unit = entry.unit
      next unless unit.account_id == @account.id && unit.status == 'active'
      next unless entry.scope_snapshot == JrcContactCenter::ConfigurationAuditSnapshot.capture(unit).fetch('scope')

      result[entry.external_id] = { unit: unit.name, department: unit.kind }
    end
  end

  def link(snapshot)
    roster = snapshot.fetch(:agents)
    by_id = roster.index_by { |row| row[:id] }
    affiliations = units
    teams = TeamMember.joins(:team).where(teams: { account_id: @account.id }).pluck(:user_id, 'teams.name').group_by(&:first)
    credentials = @account.sip_credentials.where(enabled: true, user_id: @account.users.select(:id)).includes(:user)
    candidates = roster.select { |row| row[:internal] }.group_by { |row| row[:technical] }
    links = Hash.new { |hash, key| hash[key] = [] }
    credentials.each do |sip|
      next unless digits(sip.extension)

      matches = [sip.extension, @settings.identity(sip.extension)].uniq.flat_map { |id| candidates.fetch(id, []) }
      links[matches.first[:id]] << sip if matches.one?
    end
    roster.each do |row|
      people = links[row[:id]]
      row.merge!(affiliations.fetch(row[:id], {}))
      row[:links] = people.size
      row[:name] = people.map { |sip| sip.user.name }.sort.join(', ') if people.any?
      row[:teams] = people.flat_map { |sip| teams.fetch(sip.user_id, []).map(&:last) }.uniq.sort
    end
    snapshot.fetch(:queues).each do |queue|
      queue[:members]&.each do |member|
        agent = by_id[member.delete(:ref)]
        technical = member.delete(:technical)
        next unless agent && agent[:technical] && agent[:technical] == technical

        agent[:queues] << queue[:name]
        member.merge!(agent.slice(:extension, :name, :state))
      end
    end
    snapshot.merge(account_name: @account.name)
  end
end
