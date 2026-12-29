# frozen_string_literal: true

module JrcContactCenter::BrdOperatorAccess
  PINNED = %w[
    role role_id user referencia idsiptek servidor config_id context templateSip
    host domain appPath sipAddress smallUrl soxBin arquivo favicon wsdl dominio ip_es
    ipv4 ipv6 url eai_url exactUrl movidesk_url url_integration siteUrl
  ].freeze

  private

  def operator_allowed?
    @context.fetch(:user).is_a?(SuperAdmin) && Array(@rule['operator_ids']).include?(@member.user_id) &&
      Pabx::BrdOperatorClient.configured?(@account.telephony_integration)
  end

  def operator_request
    forbidden! unless operator_allowed?

    integration = @account.telephony_integration
    Pabx::BrdInventory.new(@account).with_catalog(integration) do |_, mapping|
      client = Pabx::BrdOperatorClient.new(integration, code: @operator_code)
      session = @operation.writing? ? :with_publication_session : :with_verified_session
      client.public_send(session) { yield client, mapping }
    end
  end

  def verify_operator_targets!(values)
    forbidden! unless operator_allowed?
    values.slice(*PINNED).except(*@operation.identifiers).each do |key, value|
      forbidden! unless Array(@rule.dig('references', key)).map(&:to_s).include?(value.to_s)
    end
    permissions = Array(values['permissoes'])
    forbidden! if (permissions - Array(@rule.dig('references', 'permissoes'))).any?
    verify_operator_pair!(values) if @operation.identifiers.many?
  end

  def verify_operator_pair!(values)
    pair = values.values_at(*@operation.identifiers).join('/')
    forbidden! unless Array(@rule.dig('pairs', @operation.id)).include?(pair)
  end
end
