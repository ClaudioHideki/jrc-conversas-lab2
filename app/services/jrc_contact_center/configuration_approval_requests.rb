# frozen_string_literal: true

# Keep the Central engine intact. Only these two new native sources take the
# same source/authority lock order as their configuration writers.
module JrcContactCenter::ConfigurationApprovalRequests
  def create!(key:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_creation(account: @account, user: @user, key: key) do
      require_configuration_review!(key, kwargs)
      super
    end
  end

  def invalidate_resource!(key:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_key(account: @account, user: @user, key: key) { super }
  end

  def transition!(request_id:, **kwargs)
    JrcContactCenter::ConfigurationApprovalBoundary.with_request(account: @account, user: @user, request_id: request_id) { super }
  end

  private

  def require_configuration_review!(key, values)
    return unless JrcContactCenter::ConfigurationApprovalCatalog.include?(key)

    JrcApprovals::Ledger.key!(values.fetch(:idempotency_key))
    snapshot, actor = capture(key, values.fetch(:resource_id))
    previous = JrcApprovals::Request.where(account: @account, requester: actor, request_key: values.fetch(:idempotency_key))
    return if previous.exists?

    model = JrcContactCenter::ConfigurationApprovalCatalog::MODELS.fetch(key)
    source = model.where(account_id: @account.id).find(snapshot.fetch('resource_id'))
    JrcContactCenter::ConfigurationReview.require_for_request!(source, @user)
  end
end
