# frozen_string_literal: true

# Keep the Central engine intact. Only these two new native sources take the
# same source/authority lock order as their configuration writers.
module JrcContactCenter::ConfigurationApprovalRequests
  def create!(key:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_creation(account: @account, user: @user, key: key) { super }
  end

  def invalidate_resource!(key:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_key(account: @account, user: @user, key: key) { super }
  end

  def transition!(request_id:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_request(account: @account, user: @user, request_id: request_id) { super }
  end
end
