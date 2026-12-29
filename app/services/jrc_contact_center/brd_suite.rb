# frozen_string_literal: true

# Only unrestricted account administrators may query the tenant-wide API.
# An opt-in rule binds each action and its addressable objects to one unit.
class JrcContactCenter::BrdSuite < JrcContactCenter::PabxCatalogSync
  include JrcContactCenter::BrdSubmission
  include JrcContactCenter::BrdReceipts
  include JrcContactCenter::BrdOperatorAccess

  def initialize(context:)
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

      operation.describe.merge('targets' => targets(operation))
    end
    { units: units, unit_id: unit_id, actions: actions, receipts: recent_receipts(actions) }
  end

  def execute(id, unit_id, input, confirmation, operator_code: nil)
    access = start!
    select!(access, unit_id)
    @operation = Pabx::BrdOperations.new(id)
    forbidden! unless permitted?(@operation, access)

    @operator_code = operator_code
    forbidden! if @operator_code && !@operation.operator?
    return authenticate(input) if id == 'C011' && !confirmation

    input = recording_input(input) if @operation.recording?
    input = speech.resolve(input) if @operation.id == 'C055'
    @command = Pabx::BrdTransport.new(@operation, input)
    verify_targets!
    return write(confirmation) if @operation.writing?

    forbidden! if confirmation
    result = remote do |client, mapping|
      Pabx::BrdQuery.new(client, mapping, @command).call
    end
    AccountUser.uncached do
      current!
      verify_recording! if @operation.recording?
    end
    result.merge(state: 'observed', observed_at: Time.current.iso8601)
  end

  private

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

  def permitted?(operation, access)
    return false unless operation.direct? || operation.id == 'C011'
    return false if %w[C105 C106].include?(operation.id) && !Array(@rule['recording_export_operators']).include?(@member.user_id)
    return false if operation.id == 'C082' && @rule['self_service_sip_domain'].blank?
    return false if !operation.recording? && operation.identifiers.any? && targets(operation).empty?
    return false if operation.operator? && !operator_allowed?

    category = operation.writing? ? 'write_operations' : 'read_operations'
    return false unless Array(@rule[category]).include?(operation.id)
    return true unless operation.writing?

    action = { 'POST' => 'create', 'DELETE' => 'delete' }.fetch(operation.spec['method'], 'edit')
    access.policy.publish? && %w[call_center pabx].none? { |name| JrcContactCenter::ModuleAccess.blocked?(@member, name, action) }
  end

  def targets(operation)
    Array(@rule.dig('targets', operation.id)).map(&:to_s)
  end

  def verify_targets!
    values = @command.values
    verify_operator_targets!(values) if @operation.operator?
    return if @operation.recording?

    @operation.identifiers.each { |key| forbidden! unless targets(@operation).include?(values.fetch(key).to_s) }
    forbidden! if values['id'] && !targets(@operation).include?(values['id'].to_s)
    if values.key?('accountcode')
      mapping = Pabx::ScopeMapping.new(@account.telephony_integration)
      forbidden! unless mapping.matches?(values['accountcode'])
    end
    forbidden! if values['tronco'] && !Array(@rule['trunks']).include?(values['tronco'])
    forbidden! if values['queue'] && (values['queue'] - Array(@rule['queues'])).any?
    verify_dependencies!(values)
  end

  def verify_dependencies!(values)
    values.each do |key, value|
      next unless key.match?(/\Adestino_(out_)?(ramal|audio|ura|fila|time)\z/) || %w[role_id extension].include?(key)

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
    forbidden! unless record.recording_reference.present?

    record.recording_reference
  end

  def remote(&block)
    return operator_request(&block) if @operation.operator?

    integration = @account.telephony_integration
    Pabx::BrdInventory.new(@account).with_catalog(integration, publication: @operation.writing?, &block)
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
