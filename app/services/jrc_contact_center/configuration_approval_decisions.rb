# frozen_string_literal: true

module JrcContactCenter::ConfigurationApprovalDecisions
  def call(request_id:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_request(account: @account, user: @user, request_id: request_id) { super }
  end
end
