Rails.application.config.to_prepare do
  JrcContactCenter::ConfigurationApprovalCatalog.install!
  JrcApprovals::Requests.prepend(JrcContactCenter::ConfigurationApprovalRequests)
  JrcApprovals::Decisions.prepend(JrcContactCenter::ConfigurationApprovalDecisions)
end
