# frozen_string_literal: true

# Attach local identities only after reading the sanitized, account-scoped cache.
class Pabx::BrdLiveRoster
  def initialize(integration)
    @integration = integration
    @account = integration.account
    @settings = Pabx::Settings.new(integration)
    @mapping = Pabx::ScopeMapping.new(integration)
  end

  def call(snapshot)
    roster = snapshot.fetch(:agents)
    link_people(roster)
    link_queues(snapshot.fetch(:queues), roster.index_by { |row| row[:id] })
    snapshot.merge(account_name: @account.name)
  end

  private

  def team_names
    TeamMember.joins(:team).where(teams: { account_id: @account.id }).pluck(:user_id, 'teams.name').group_by(&:first)
  end

  def credentials
    @account.sip_credentials.where(enabled: true, user_id: @account.users.select(:id)).includes(:user)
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

  def link_people(roster)
    affiliations = units
    teams = team_names
    links = linked_credentials(roster)
    roster.each do |row|
      people = links[row[:id]]
      row.merge!(affiliations.fetch(row[:id], {}))
      row[:links] = people.size
      row[:name] = people.map { |sip| sip.user.name }.sort.join(', ') if people.any?
      row[:teams] = affiliations_for(people, teams)
    end
  end

  def affiliations_for(people, teams)
    people.flat_map { |sip| teams.fetch(sip.user_id, []).map(&:last) }.uniq.sort
  end

  def linked_credentials(roster)
    candidates = roster.select { |row| row[:internal] }.group_by { |row| row[:technical] }
    links = Hash.new { |hash, key| hash[key] = [] }
    credentials.each do |sip|
      next unless sip.extension.to_s.match?(/\A\d{1,20}\z/)

      matches = [sip.extension, @settings.identity(sip.extension)].uniq.flat_map { |id| candidates.fetch(id, []) }
      links[matches.first[:id]] << sip if matches.one?
    end
    links
  end

  def link_queues(queues, by_id)
    queues.each do |queue|
      queue[:members]&.each do |member|
        agent = by_id[member.delete(:ref)]
        technical = member.delete(:technical)
        next unless agent && agent[:technical] && agent[:technical] == technical

        agent[:queues] << queue[:name]
        member.merge!(agent.slice(:extension, :name, :state))
      end
    end
  end
end
