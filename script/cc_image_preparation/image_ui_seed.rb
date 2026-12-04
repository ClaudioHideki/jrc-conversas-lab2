# frozen_string_literal: true

# Only the exact image and the already owned, disposable Backoffice smoke services.
require 'json'
require 'securerandom'

prefix = "jrc-bo-candidate-#{ENV.fetch('GITHUB_RUN_ID')}-#{ENV.fetch('GITHUB_RUN_ATTEMPT')}"
owned = ENV['JRC_CC_IMAGE_UI'] == '1' && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
        Rails.env.production? && ActiveRecord::Base.connection_db_config.database == 'backoffice_candidate_smoke_test' &&
        ENV['POSTGRES_HOST'] == "#{prefix}-pg" && ENV['REDIS_URL'] == "redis://#{prefix}-redis:6379/15"
raise 'Exclusive synthetic image services required' unless owned
raise 'Exact image revision required' unless File.read('/app/.git_sha').strip == ENV.fetch('CANDIDATE_SHA')
raise 'No external analysis provider allowed' if ENV['SUPABASE_URL'].present? || ENV['SUPABASE_SERVICE_ROLE_KEY'].present?

name = "SYNTHETIC Control Desk image #{ENV.fetch('GITHUB_RUN_ID')}"
raise 'Image session already exists; do not repeat initialization' if Account.exists?(name: name)

require Rails.root.join('script/jrc_call_center_synthetic_password')

session = ApplicationRecord.transaction do
  account = Account.create!(name: name, locale: 'pt_BR')
  account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs', 'jrc_crm')
  role = CustomRole.create!(account: account, name: 'SYNTHETIC explicit image review',
                            permissions: JrcContactCenter::ModulePolicy::PERMISSIONS)
  unit = JrcContactCenter::Unit.create!(account: account, name: 'SYNTHETIC image unit', code: 'IMAGE-HML', kind: 'sac')
  targets = %w[desktop-light desktop-dark mobile-light mobile-dark].index_with do |mode|
    %w[operator denied].index_with do |kind|
      password = JrcContactCenter::SyntheticPassword.generate
      user = User.new(name: "SYNTHETIC #{mode} #{kind}", email: "cc-image-#{SecureRandom.hex(8)}@example.test",
                      password: password, confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
      user.skip_confirmation_notification!
      user.save!
      member = AccountUser.create!(account: account, user: user, role: :agent, custom_role: kind == 'operator' ? role : nil)
      JrcContactCenter::AccessGrant.create!(account: account, account_user: member, eligible: kind == 'operator')
      if kind == 'operator'
        JrcCrm::UserBusinessUnit.create!(account: account, user: user, scope: 'GROUP', active: true, structure_managed: true)
      end
      { user_id: user.id, email: user.email, password: password }
    end
  end
  raise 'No telephony provider may be connected to the synthetic image account' if account.telephony_integration.present?

  { source_sha: ENV.fetch('CANDIDATE_SHA'), account_id: account.id, unit_id: unit.id,
    explicit_synthetic_grants_only: true, external_provider_connected: false, targets: targets }
end

# Redirect this complete output to a private runner file, never to the Actions log/artifact.
puts JSON.generate(session)
