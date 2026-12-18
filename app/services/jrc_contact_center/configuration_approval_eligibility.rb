# frozen_string_literal: true

# Central authority and the native Call Center authority are both required.
# Every other catalog keeps the original eligibility implementation unchanged.
module JrcContactCenter::ConfigurationApprovalEligibility
  def capable?(member)
    return false unless super
    return true unless JrcContactCenter::ConfigurationApprovalCatalog.include?(@catalog_key)

    member.reload
    context = { account: @account, account_user: member, user: member.user.reload }
    policy = JrcContactCenter::ModulePolicy.new(context, :contact_center)
    if @resource_id
      model = JrcContactCenter::ConfigurationApprovalCatalog::MODELS.fetch(@catalog_key)
      source = model.where(account_id: @account.id).find(@resource_id)
      return JrcContactCenter::ConfigurationApprovalCatalog.verify(source, member.user)
    end

    @account.feature_enabled?('audit_logs') && policy.approve? && policy.audit?
  rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError, JrcApprovals::Error
    false
  end
end
