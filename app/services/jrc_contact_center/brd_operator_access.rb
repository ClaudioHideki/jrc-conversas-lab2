# frozen_string_literal: true

module JrcContactCenter::BrdOperatorAccess
  PINNED = %w[
    role role_id user referencia idsiptek servidor config_id context templateSip
    host domain appPath sipAddress smallUrl soxBin arquivo favicon wsdl dominio ip_es
    ipv4 ipv6 url eai_url exactUrl movidesk_url url_integration siteUrl
  ].freeze

  # Local setup checks only. Listing a card never grants access to a command.
  def operator_overview
    return unless @member.administrator?

    access = authorize!
    return if JrcContactCenter::ModuleAccess.blocked?(@member, 'call_center')

    integration = @account.telephony_integration
    return setup_for_super_admin('CLIENT') unless enabled? && integration

    operator_setup(access, integration)
  rescue Pundit::NotAuthorizedError
    nil
  end

  private

  def operator_setup(access, integration)
    prepare_source!(integration)
    configured = Pabx::BrdOperatorClient.configured?(integration)
    return setup_for_super_admin('IDENTITY') if super_admin? && !configured

    units = operator_units(access, integration)
    return setup_for_super_admin('SCOPE') if units.empty?
    return { units: [], reason: 'IDENTITY' } unless configured

    { units: units, reason: nil }
  rescue Pabx::Error, Pundit::NotAuthorizedError
    setup_for_super_admin('SCOPE')
  end

  def super_admin?
    @context.fetch(:user).is_a?(SuperAdmin)
  end

  def setup_for_super_admin(reason)
    { units: [], reason: reason } if super_admin?
  end

  def operator_grant(rule)
    JrcContactCenter::BrdOperatorGrant.new(@member, rule, super_admin: super_admin?)
  end

  def operator_units(access, integration)
    scope = JrcContactCenter::PabxPublicationScope.new(integration, 'operations')
    active_units(access).order(:name, :id).filter_map do |unit|
      rule = scope.for_unit(unit)
      next unless rule && operator_grant(rule).listed?

      { id: unit.id, name: unit.name }
    end
  end

  def operator_operation_allowed?(operation)
    return false unless operator_grant(@rule).allows?(operation)
    return false unless Pabx::BrdOperatorClient.configured?(@account.telephony_integration)
    return did_directory_allowed? if %w[A054 A055 A056 A057].include?(operation.id)
    return Array(@rule['read_operations']).include?('A047') if Pabx::BrdOperatorProbe::CONTEXTS.include?(operation.id)

    true
  end

  def operator_customer
    Pabx::ScopeMapping.new(@account.telephony_integration).accountcode.to_s
  end

  def did_directory_allowed?
    customer = operator_customer
    customer.match?(/\A[1-9]\d{0,14}\z/) && Array(@rule['read_operations']).include?('A054') &&
      Array(@rule.dig('targets', 'A054')).map(&:to_s).include?(customer)
  end

  def operator_request
    forbidden! unless operator_operation_allowed?(@operation)

    integration = @account.telephony_integration
    Pabx::BrdInventory.new(@account).with_catalog(integration) do |_, mapping|
      client = Pabx::BrdOperatorClient.new(integration, code: @operator_code)
      session = @operation.writing? ? :with_publication_session : :with_verified_session
      client.public_send(session) { yield client, mapping }
    end
  end

  def verify_operator_targets!(values)
    forbidden! unless operator_operation_allowed?(@operation)
    forbidden! if @operation.id == 'A054' && values['id'].to_s != operator_customer
    verify_operator_references!(values)
    verify_operator_pair!(values) if @operation.identifiers.many?
  end

  def verify_operator_references!(values)
    values.slice(*PINNED).except(*@operation.identifiers).each do |key, value|
      forbidden! unless Array(@rule.dig('references', key)).map(&:to_s).include?(value.to_s)
    end
    permissions = Array(values['permissoes'])
    forbidden! if (permissions - Array(@rule.dig('references', 'permissoes'))).any?
  end

  def verify_operator_pair!(values)
    pair = values.values_at(*@operation.identifiers).join('/')
    forbidden! unless Array(@rule.dig('pairs', @operation.id)).include?(pair)
  end
end
