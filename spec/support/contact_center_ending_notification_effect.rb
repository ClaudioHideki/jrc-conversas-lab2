# frozen_string_literal: true

# Technical synthetic origin/effect only; API and broker acceptance are separate.
RSpec.shared_context 'with an owned native ending notification effect' do
  include_context 'with native typed ending schema evidence'

  let(:recipient_user) { create(:user, account: account, role: :agent) }
  let(:recipient) do
    row = account.account_users.find_by!(user: recipient_user)
    row.update!(jrc_projects_enabled: true, jrc_projects_permissions: { 'projects.project.view' => true, 'projects.task.view' => true })
    project = JrcProjects::Project.where(account: account).sole
    JrcProjects::ProjectMember.create!(account: account, project: project, user: recipient_user, role: 'viewer')
    row
  end
  let(:typed_version) do
    recipient
    row = JrcContactCenter::EndingActions::Catalogue.new(account: account).call.fetch('entries').sole
    actions = row.fetch('actions').deep_dup
    actions.first.fetch('parameters').fetch('attributes')['assignee_id'] = recipient_user.id.to_s
    publish_typed_schema_definition('notify_owner' => true, 'actions' => actions)
  end
  let(:attempt) { typed_attempt(consent: typed_consent) }
  let(:delivery) do
    JrcContactCenter::EndingActions::ExecuteDestinationAttempt.new(account: account, attempt_id: attempt.id).call
    JrcContactCenter::EndingNotificationDelivery.where(account: account, execution_id: attempt.reload.execution.id).sole
  end

  before(:context) do
    config = ApplicationRecord.connection_db_config.configuration_hash
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            ApplicationRecord.connection.current_database == 'corporate_gratuity_disposable'
    raise 'Exclusive synthetic notification database required' unless owned && !ApplicationRecord.connection.transaction_open?

    unless ApplicationRecord.connection.table_exists?(:jrc_contact_center_ending_notification_deliveries)
      raise 'Apply the prospective notification migration in the owned CI setup before running these examples'
    end
  end

  around do |example|
    jobs = [JrcContactCenter::EndingDestinationJob, JrcContactCenter::EndingNotificationJob]
    previous = jobs.to_h { |job| [job, job._test_adapter] }
    jobs.each { |job| job.enable_test_adapter(ActiveJob::QueueAdapters::TestAdapter.new) }
    example.run
  ensure
    previous&.each { |job, adapter| job.enable_test_adapter(adapter) }
  end

end
