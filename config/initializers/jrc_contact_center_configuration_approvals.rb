Rails.application.config.to_prepare do
  JrcContactCenter::ConfigurationApprovalCatalog.install!
  JrcApprovals::Eligibility.prepend(JrcContactCenter::ConfigurationApprovalEligibility)
  JrcApprovals::DecisionOptions.singleton_class.prepend(JrcContactCenter::ConfigurationApprovalOptions)
  JrcApprovals::Requests.prepend(JrcContactCenter::ConfigurationApprovalRequests)
  JrcApprovals::Decisions.prepend(JrcContactCenter::ConfigurationApprovalDecisions)
end
