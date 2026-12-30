# frozen_string_literal: true

module JrcContactCenter::BrdOperatorSessions
  def connect_operator(unit_id, password:, code:)
    select_individual!(unit_id)
    identity = individual_identity
    session = session_for(identity)
    session.limit_login!(@account.id, @member.user_id)
    integration = @account.telephony_integration
    bearer = Pabx::BrdInventory.new(@account).with_catalog(integration) do
      Pabx::BrdOperatorClient.new(integration, identity: identity).authenticate!(password, code)
    end
    AccountUser.uncached { current! }
    forbidden! unless identity == individual_identity

    session.issue(bearer).merge(unit_id: @unit.id)
  end

  # The provider's logout revokes every token, including other devices.
  def disconnect_operator(unit_id, handle)
    select_individual!(unit_id)
    session_for(individual_identity).disconnect(handle)
  end

  private

  def select_individual!(unit_id)
    access = start!
    select!(access, unit_id)
    forbidden! unless operator_grant(@rule).individual?

    @operation = Pabx::BrdOperations::CATALOG.each_key.lazy.map { |id| Pabx::BrdOperations.new(id) }.find do |operation|
      operation.operator? && permitted?(operation, access)
    end
    forbidden! unless @operation
  end

  def individual_identity
    actor = @context.fetch(:user)
    provider_id = operator_grant(@rule).provider_id
    email = actor.email.to_s.strip
    forbidden! unless provider_id && actor.id == @member.user_id && email.present?
    forbidden! if email.casecmp?(@account.telephony_integration.pabx_username.to_s.strip)

    { id: provider_id, email: email }
  end

  def session_for(identity)
    binding = [@account.id, @member.id, @member.user_id, @browser_id, @unit.id, @scope, @origin, @identity, @rule, identity]
    JrcContactCenter::BrdOperatorSession.new(binding)
  end

  def operator_client(integration)
    unless operator_grant(@rule).individual?
      forbidden! if @operator_session
      return Pabx::BrdOperatorClient.new(integration, code: @operator_code)
    end

    forbidden! if @operator_code
    identity = individual_identity
    session = session_for(identity)
    bearer = session.fetch(@operator_session)
    Pabx::BrdOperatorClient.new(integration, identity: identity).resume!(bearer) { session.disconnect(@operator_session) }
  end
end
