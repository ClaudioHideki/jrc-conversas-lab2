# frozen_string_literal: true

# The delegate must hold its own native source right, independently of the
# principal's current eligibility. This only removes unavailable UI actions.
module JrcContactCenter::ConfigurationApprovalOptions
  def call(account:, user:, record:)
    key = "#{record.module_key}.#{record.event_key}"
    return super unless JrcContactCenter::ConfigurationApprovalCatalog.include?(key)

    model = JrcContactCenter::ConfigurationApprovalCatalog::MODELS.fetch(key)
    return [] unless record.resource_type == model.name

    source = model.where(account_id: account.id).find(record.resource_id)
    return [] unless JrcContactCenter::ConfigurationApprovalCatalog.permitted?(source, user, :approve)

    super
  rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError
    []
  end
end
