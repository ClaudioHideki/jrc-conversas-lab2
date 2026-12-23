# frozen_string_literal: true

# The external write contract is commissioned independently from read access.
class JrcContactCenter::PabxPublicationScope
  def initialize(integration, resource)
    @settings = Pabx::Settings.new(integration)
    @contract = JSON.parse(ENV.fetch('JRC_BRD_PUBLISH_SCOPE', '{}'))
    @resource = resource
    valid = @contract.is_a?(Hash) && @contract['account_id'] == integration.account_id &&
            @contract['integration_id'] == integration.id && @contract['url'] == @settings.data.fetch('base_url') &&
            @contract['accountcode'] == Pabx::ScopeMapping.new(integration).accountcode &&
            @contract['units'].is_a?(Hash)
    raise Pundit::NotAuthorizedError unless valid
  rescue JSON::ParserError
    raise Pundit::NotAuthorizedError
  end

  def for_unit(unit)
    rule = @contract['units'][unit.id.to_s]
    return unless rule.is_a?(Hash) && rule['resources'].is_a?(Array) && rule['resources'].include?(@resource)

    scope = JrcContactCenter::ConfigurationAuditSnapshot.capture(unit).fetch('scope')
    keys = %w[issuer_company_id business_unit_id]
    return unless keys.all? { |key| rule.key?(key) && rule[key]&.to_s == scope[key] }

    rule
  end
end
