# frozen_string_literal: true

# A fresh remote observation is required both for preview and for a local link.
# No provider request is made while holding database locks.
class JrcContactCenter::PabxCatalog
  def initialize(context:, resource:)
    @context = context
    @account = context.fetch(:account)
    @member = context.fetch(:account_user)
    @resource = resource
  end

  def consult
    raise ActiveRecord::RecordNotFound unless Pabx::BrdCatalog::RESOURCES.key?(@resource)

    authorize!
    integration = @account.telephony_integration
    return { state: 'disabled' } unless enabled?
    return { state: 'unconfigured' } unless integration

    @identity = identity(integration)
    rows = Pabx::BrdInventory.new(@account).catalog(@resource, integration)
    AccountUser.uncached do
      access = authorize_current!
      result = { state: 'ok', items: rows, observed_at: Time.current.iso8601 }
      result.merge!(compare(rows, access)) if @resource == 'queues'
      result
    end
  rescue Pabx::Error => e
    state = { 'CONFIGURATION_MISSING' => 'unconfigured', 'TENANT_MISMATCH' => 'mismatch',
              'INVALID_SCOPE_MAPPING' => 'mismatch', 'INVALID_RESPONSE' => 'invalid' }.fetch(e.code, 'unavailable')
    { state: state }
  end

  def verify_write!(record)
    access = authorize_current!(lock: true)
    action = record&.persisted? ? 'edit' : 'create'
    denied = %w[pabx call_center].any? { |name| JrcContactCenter::ModuleAccess.blocked?(@member, name, action) }
    raise Pundit::NotAuthorizedError if denied
    return access unless record

    access.units.where(status: 'active').find(record.unit_id)
    access.queues.find(record.id) if record.persisted?
    access
  end

  private

  def enabled?
    @account.id.positive? && ENV.fetch('JRC_BRD_READ_ACCOUNT_ID', '') == @account.id.to_s
  end

  def identity(integration)
    [integration.id, Pabx::Settings.new(integration).fingerprint]
  end

  def authorize_current!(lock: false)
    access = authorize!
    integration = @account.telephony_integration
    integration&.lock! if lock
    raise Pundit::NotAuthorizedError unless enabled? && integration && @identity == identity(integration)

    access
  end

  def authorize!
    @member.reload
    @account.reload
    user = @context.fetch(:user).reload
    access = JrcContactCenter::AccessScope.new(user_context: @context)
    corporate = JrcContactCenter::OrganizationalScope.new(account: @account, account_user: @member)
    policy = access.policy
    authorized = policy.administer? || (@resource == 'queues' && policy.desk_read?(:administer))
    allowed = user.active_for_authentication? && authorized && policy.configure? && access.full_access? && !corporate.restricted?
    raise Pundit::NotAuthorizedError unless allowed && !JrcContactCenter::ModuleAccess.blocked?(@member, 'pabx')

    access
  end

  def compare(rows, access)
    units = access.units.where(status: 'active').order(:name, :id).pluck(:id, :name).map { |id, name| { id: id, name: name } }
    queues = access.queues.includes(:unit).order(:name, :id).to_a
    linked = queues.index_by(&:external_ref)
    remote = rows.index_by { |row| "brd:queue:#{row.fetch(:id)}" }
    integration = @account.telephony_integration
    origin = [@account.id, @member.id, integration.id, integration.updated_at, Pabx::ScopeMapping.new(integration).accountcode]
    remote.each do |ref, row|
      row[:revision] = JrcContactCenter::ConfigurationRevision.content_token([origin, row])
      local = linked[ref]
      row[:local] = describe(local) if local
    end
    available = queues.select { |queue| queue.service_kind == 'voice' && queue.external_ref.blank? && queue.unit.status == 'active' }
    missing = queues.select { |queue| queue.external_ref.to_s.start_with?('brd:queue:') && !remote.key?(queue.external_ref) }
    { units: units, available: available.map { |queue| describe(queue) }, missing: missing.map { |queue| describe(queue) } }
  end

  def describe(queue)
    { id: queue.id, name: queue.name, unit_id: queue.unit_id, unit: queue.unit.name, status: queue.status,
      revision: JrcContactCenter::ConfigurationRevision.token(queue) }
  end
end
