# frozen_string_literal: true

# Only a server-side grant on this validated unit may delegate operator commands.
# An existing operator_ids entry alone has never constituted such a grant.
class JrcContactCenter::BrdOperatorGrant
  def initialize(member, rule, super_admin:)
    @member = member
    @rule = rule
    @super_admin = super_admin
  end

  def listed?
    return false unless @member.administrator? && listed_in?('operators') && listed_in?('operator_ids')

    @super_admin || delegated_codes.any?
  end

  def allows?(operation)
    return false unless listed? && operation.operator? && operation.direct?
    return true if @super_admin

    delegated_codes.include?(operation.id) && prerequisite_allowed?(operation.id)
  end

  def targets(operation, ids)
    probe = JrcContactCenter::BrdSubmission::PROBES[operation.id]
    return ids if @super_admin || !probe

    ids & Array(@rule.dig('targets', probe)).map(&:to_s)
  end

  private

  def listed_in?(key)
    ids = @rule[key]
    return Array(ids).include?(@member.user_id) if @super_admin

    ids.is_a?(Array) && ids.include?(@member.user_id)
  end

  def delegated_codes
    @delegated_codes ||= validated_delegation
  end

  def validated_delegation
    grants = @rule['operator_delegations']
    return [] unless grants.is_a?(Hash)

    codes = grants[@member.user_id.to_s]
    return [] unless codes.is_a?(Array) && codes.all? { |code| direct_operator_code?(code) }

    codes
  end

  def direct_operator_code?(code)
    return false unless Pabx::BrdOperations::CATALOG.key?(code)

    operation = Pabx::BrdOperations.new(code)
    operation.operator? && operation.direct?
  end

  def prerequisite_allowed?(id)
    probe = JrcContactCenter::BrdSubmission::PROBES[id]
    probe = 'A054' if Pabx::BrdOperatorProbe::DIDS.include?(id)
    probe = 'A047' if Pabx::BrdOperatorProbe::CONTEXTS.include?(id)
    return true unless probe

    delegated_codes.include?(probe) && Array(@rule['read_operations']).include?(probe)
  end
end
