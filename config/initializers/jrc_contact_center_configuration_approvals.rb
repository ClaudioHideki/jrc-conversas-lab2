Rails.application.config.to_prepare do
  JrcContactCenter::ConfigurationApprovalCatalog.install!
end
