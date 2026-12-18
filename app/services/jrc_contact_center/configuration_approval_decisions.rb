# frozen_string_literal: true

module JrcContactCenter::ConfigurationApprovalDecisions
  def call(request_id:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_request(account: @account, user: @user, request_id: request_id) do |key|
      if JrcContactCenter::ConfigurationApprovalCatalog.include?(key)
        record = JrcApprovals::Request.where(account_id: @account.id).find(request_id)
        model = JrcContactCenter::ConfigurationApprovalCatalog::MODELS.fetch(key)
        raise ActiveRecord::RecordNotFound unless record.resource_type == model.name

        source = model.where(account_id: @account.id).find(record.resource_id)
        raise Pundit::NotAuthorizedError unless JrcContactCenter::ConfigurationApprovalCatalog.permitted?(source, @user, :approve)
      end
      super
    end
  end
end
