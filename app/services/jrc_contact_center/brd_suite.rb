# frozen_string_literal: true

# Only unrestricted account administrators may query the tenant-wide API.
# An opt-in rule binds each action and its addressable objects to one unit.
class JrcContactCenter::BrdSuite < JrcContactCenter::PabxCatalogSync
  include JrcContactCenter::BrdSubmission
  include JrcContactCenter::BrdReceipts
  include JrcContactCenter::BrdOperatorAccess
  include JrcContactCenter::BrdOperatorSessions

  def initialize(context:, browser_id: nil)
    @browser_id = browser_id
    super(context: context, resource: 'operations')
  end

  def index(unit_id)
    access = start!
    units = active_units(access).order(:name).pluck(:id, :name).map { |id, name| { id: id, name: name } }
    return { units: units } unless unit_id

    select!(access, unit_id)
    actions = Pabx::BrdOperations::CATALOG.keys.filter_map do |id|
      operation = Pabx::BrdOperations.new(id)
      next unless permitted?(operation, access)

      item = operation.describe.merge('targets' => targets(operation))
      item['customer'] = operator_customer if %w[A054 A055 A056 A057].include?(id)
      item
    end
    { units: units, unit_id: unit_id, actions: actions, receipts: recent_receipts(actions) }
  end

  def execute(id, unit_id, input, confirmation, **authentication)
    select_operation!(id, unit_id, **authentication)
    return authenticate(input) if id == 'C011' && !confirmation

    prepare_command(input)
    return write(confirmation) if @operation.writing?

    forbidden! if confirmation

    query
  end

  private

  def select_operation!(id, unit_id, operator_code: nil, operator_session: nil)
    access = start!
    select!(access, unit_id)
    @operation = Pabx::BrdOperations.new(id)
    forbidden! unless permitted?(@operation, access)

    @operator_code = operator_code
    @operator_session = operator_session
    forbidden! if (@operator_code || @operator_session) && !@operation.operator?
  end

  def prepare_command(input)
    input = recording_input(input) if @operation.recording?
    input = speech.resolve(input) if @operation.id == 'C055'
    raise Pabx::Error, 'INVALID_REQUEST' if %w[A055 A056].include?(@operation.id) && !input['alias'].to_s.match?(Pabx::BrdOperatorProbe::NUMBER)

    @command = Pabx::BrdTransport.new(@operation, input)
    verify_targets!
  end

  def query
    result = remote do |client, mapping|
      Pabx::BrdQuery.new(client, mapping, @command).call
    end
    AccountUser.uncached do
      current!
      verify_recording! if @operation.recording?
    end
    result.merge(state: 'observed', observed_at: Time.current.iso8601)
  end

  def start!
    access = authorize!
    forbidden! if JrcContactCenter::ModuleAccess.blocked?(@member, 'call_center')
    forbidden! unless enabled? && @account.telephony_integration

    prepare_source!(@account.telephony_integration)
    access
  end

  def select!(access, id, lock: false)
    bind_unit(access, id, lock: lock)
    @rule = JrcContactCenter::PabxPublicationScope.new(@account.telephony_integration, 'operations').for_unit(@unit)
    forbidden! unless @rule && Array(@rule['operators']).include?(@member.user_id)
  end

  def current!(lock: false)
    prior = [@rule, @scope]
    access = authorize_current!(lock: lock)
    forbidden! if JrcContactCenter::ModuleAccess.blocked?(@member, 'call_center')
    select!(access, @unit.id, lock: lock)
    forbidden! unless prior == [@rule, @scope] && permitted?(@operation, access)
  end

  def forbidden!
    raise Pundit::NotAuthorizedError
  end

  def export_restricted?(id)
    %w[C105 C106].include?(id) && Array(@rule['recording_export_operators']).exclude?(@member.user_id)
  end

  def available?(operation)
    return false if export_restricted?(operation.id)
    return false if operation.id == 'C082' && @rule['self_service_sip_domain'].blank?

    operation.recording? || operation.identifiers.empty? || targets(operation).any?
  end

  def permitted?(operation, access)
    return false unless operation.direct? || operation.id == 'C011'
    return false unless available?(operation)
    return false unless enabled_for_rule?(operation)
    return true unless operation.writing?

    publication_allowed?(operation, access)
  end

  def enabled_for_rule?(operation)
    return false if operation.operator? && !operator_operation_allowed?(operation)

    category = operation.writing? ? 'write_operations' : 'read_operations'
    Array(@rule[category]).include?(operation.id)
  end

  def publication_allowed?(operation, access)
    action = { 'POST' => 'create', 'DELETE' => 'delete' }.fetch(operation.spec['method'], 'edit')
    access.policy.publish? && %w[call_center pabx].none? { |name| JrcContactCenter::ModuleAccess.blocked?(@member, name, action) }
  end

  def targets(operation)
    ids = Array(@rule.dig('targets', operation.id)).map(&:to_s)
    return ids & [operator_customer] if operation.id == 'A054'
    return operator_grant(@rule).targets(operation, ids) if operation.operator?

    ids
  end

  def verify_targets!
    values = @command.values
    verify_operator_targets!(values) if @operation.operator?
    return if @operation.recording?

    verify_identifiers!(values)
    verify_routing!(values)
    verify_dependencies!(values)
  end

  def verify_identifiers!(values)
    allowed = targets(@operation)
    @operation.identifiers.each { |key| forbidden! unless allowed.include?(values.fetch(key).to_s) }
    forbidden! if values['id'] && allowed.exclude?(values['id'].to_s)
  end

  def verify_routing!(values)
    if values.key?('accountcode')
      mapping = Pabx::ScopeMapping.new(@account.telephony_integration)
      forbidden! unless mapping.matches?(values['accountcode'])
    end
    forbidden! if values['tronco'] && Array(@rule['trunks']).exclude?(values['tronco'])
    forbidden! if values['queue'] && (values['queue'] - Array(@rule['queues'])).any?
  end

  def dependency?(key)
    key.match?(/\Adestino_(out_)?(ramal|audio|ura|fila|time)\z/) || %w[role_id extension].include?(key)
  end

  def verify_dependencies!(values)
    values.each do |key, value|
      next unless dependency?(key)

      forbidden! unless Array(@rule.dig('references', key)).map(&:to_s).include?(value.to_s)
    end
    return unless values.key?('order')

    forbidden! unless (values['order'].keys - targets(@operation)).empty?
  end

  def recording_input(input)
    @record_id = input['record_id'].to_s
    forbidden! unless @record_id.match?(/\A[1-9]\d{0,17}\z/)

    @recording_reference = authorized_recording
    field = %w[C110 C114].include?(@operation.id) ? 'link' : 'name'
    { field => @recording_reference }
  end

  def verify_recording!
    forbidden! unless @recording_reference == authorized_recording
  end

  def authorized_recording
    allowed = Pabx::Access.new(account: @account, user: @context.fetch(:user)).records
    record = allowed.find_by!(id: @record_id, has_recording: true)
    forbidden! if record.recording_reference.blank?

    record.recording_reference
  end

  def remote(&)
    return operator_request(&) if @operation.operator?

    integration = @account.telephony_integration
    Pabx::BrdInventory.new(@account).with_catalog(integration, publication: @operation.writing?, &)
  end

  def authenticate(input)
    integration = @account.telephony_integration
    Pabx::BrdInventory.new(@account).with_catalog(integration, two_factor_code: input.fetch('two_factor_code', '')) do |client, _|
      AccountUser.uncached { current! }
      client.remember_verified_login!
      { state: 'observed', rows: [{ 'status' => 'Autenticação e empresa verificadas' }] }
    end
  end
end
