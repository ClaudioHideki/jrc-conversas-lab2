# frozen_string_literal: true

class JrcContactCenter::AgentDirectory
  def initialize(context:)
    @context = context
    @account = context.fetch(:account)
    @actor = context.fetch(:account_user)
    @access = JrcContactCenter::AccessScope.new(user_context: context)
  end

  def authorized?
    @actor.administrator? && @actor.account_id == @account.id && @actor.user_id == @context.fetch(:user).id &&
      @access.policy.configure? && @access.policy.administer? &&
      !JrcContactCenter::OrganizationalScope.new(account: @account, account_user: @actor).restricted? &&
      TeamPolicy.new(@context, ::Team).index?
  end

  def select_unit!(id)
    raise Pundit::NotAuthorizedError unless authorized?

    JrcContactCenter::AccessAuthorization.new(context: @context).authorize!
    @unit = @access.units.where(account: @account, status: 'active').find(id)
    @scope = JrcContactCenter::ConfigurationAuditSnapshot.capture(@unit).fetch('scope')
  end

  def list
    profiles = records.index_by(&:account_user_id)
    members = @account.account_users.includes(:user).order(:id).to_a
    team_map = teams_by_user
    sip = @account.sip_credentials.select(:id, :user_id, :extension).index_by(&:user_id)
    assignments = queue_assignments
    paused = pause_times
    rows = members.filter_map do |member|
      next unless in_scope?(member)

      profile = profiles[member.id]
      teams = team_map.fetch(member.user_id, [])
      credential = sip[member.user_id]
      identity(member, teams, credential).merge(
        profile: profile_data(profile, teams, credential),
        queues: assignments.fetch(member.id, []), paused_at: paused[member.id]
      )
    end
    { unit_id: @unit.id, items: rows, can_see_pauses: @access.policy.supervise? }
  end

  def save!(id, fields, revision)
    member = @account.account_users.lock.find(fields.fetch('account_user_id'))
    raise ActiveRecord::RecordNotFound unless in_scope?(member)

    profile = records.lock.find_or_initialize_by(account_user: member)
    if id
      raise ActiveRecord::RecordNotFound unless profile.persisted? && profile.id.to_s == id.to_s

      JrcContactCenter::ConfigurationRevision.check!(profile, revision)
    elsif profile.persisted?
      raise JrcContactCenter::OperationError.new('agent_already_configured', status: :conflict)
    end
    profile.scope_snapshot = @scope if profile.new_record?
    profile.assign_attributes(fields.except('account_user_id'))
    if profile.enabled? && !eligible?(member)
      raise JrcContactCenter::OperationError, 'ineligible_member'
    end
    if profile.team_id && !JrcContactCenter::TeamState.source_active?(account: @account, team_id: profile.team_id)
      raise JrcContactCenter::OperationError, 'inactive_team'
    end
    profile.save!
    profile.id
  end

  private

  def records
    JrcContactCenter::AgentProfile.where(account: @account, unit: @unit, scope_snapshot: @scope)
  end

  def eligible?(member)
    @eligible ||= JrcContactCenter::AccessGrant.where(account: @account, eligible: true).pluck(:account_user_id).to_set
    @eligible.include?(member.id) && member.user.active_for_authentication?
  end

  def in_scope?(member)
    @scope_cache ||= {}
    return @scope_cache[member.id] if @scope_cache.key?(member.id)

    organization = JrcContactCenter::OrganizationalScope.new(account: @account, account_user: member)
    @scope_cache[member.id] = !organization.restricted? || organization.units.exists?(id: @unit.id)
  end

  def identity(member, teams, credential)
    { member_id: member.id, name: member.user.available_name, user_id: member.user_id, eligible: eligible?(member),
      teams: teams, sip: credential && { id: credential.id, extension: credential.extension } }
  end

  def profile_data(profile, teams, credential)
    return unless profile

    fields = profile.as_json(only: %i[id enabled skills notes participation receive_calls accept_transfers chat_capacity voice_capacity])
    fields.merge('team_id' => teams.find { |team| team[:id] == profile.team_id }&.fetch(:id),
                 'sip_credential_id' => credential&.id == profile.sip_credential_id ? credential&.id : nil,
                 'revision' => JrcContactCenter::ConfigurationRevision.token(profile))
  end

  def teams_by_user
    inactive = JrcContactCenter::TeamState.where(account: @account, active: false).select(:team_id)
    teams = @account.teams.where.not(id: inactive).order(:name).pluck(:id, :name).to_h
    heads = JrcContactCenter::TeamSupervision.where(account: @account, team_id: teams.keys, kind: 'primary',
                                                   account_user_id: @account.account_users.select(:id)).includes(account_user: :user)
    supervisors = heads.index_by(&:team_id)
    TeamMember.where(team_id: teams.keys).pluck(:user_id, :team_id).group_by(&:first).transform_values do |pairs|
      pairs.map do |_, id|
        head = supervisors[id]&.account_user
        { id: id, name: teams[id], supervisor: head && in_scope?(head) ? head.user.available_name : nil }
      end
    end
  end

  def unit_queues
    @access.queues.where(unit: @unit).select(:id)
  end

  def queue_assignments
    now = Time.current
    active = JrcContactCenter::QueueMembership.where(account: @account, queue_id: unit_queues, active: true)
                                              .where('starts_at IS NULL OR starts_at <= ?', now)
                                              .where('ends_at IS NULL OR ends_at > ?', now)
    active.includes(:queue).group_by(&:account_user_id).transform_values do |rows|
      rows.map { |m| { name: m.queue.name, priority: m.priority, supervisor: m.role == 'supervisor' || m.settings['supervises'] == true } }
    end
  end

  def pause_times
    return {} unless @access.policy.supervise?

    latest = @access.agent_state_events.select('DISTINCT ON (account_user_id) account_user_id, state, started_at, queue_id')
                    .reorder(:account_user_id, started_at: :desc, id: :desc)
    ids = unit_queues.map(&:id).to_set
    latest.select { |event| event.state == 'paused' && ids.include?(event.queue_id) }
          .to_h { |event| [event.account_user_id, event.started_at] }
  end
end
