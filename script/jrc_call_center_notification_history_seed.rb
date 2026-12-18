# frozen_string_literal: true

# Additional owned history data, appended after every original browser graph.
# The native domain services commit real effects; direct invocation is explicitly
# not broker/worker or external-provider acceptance.
class JrcContactCenter::SyntheticNotificationHistorySeed
  CODE = 'SYNTHETIC_NOTIFICATION_HISTORY'

  def self.call(projects:)
    names = projects.map { |project| "#{project}-notification-history" }
    targets = JrcContactCenter::SyntheticPauseSeed.call(projects: names, scenarios: %w[recordings])
    projects.index_with do |project|
      target = targets.fetch("#{project}-notification-history").fetch('recordings')
      new(project, target).call
    end
  end

  def initialize(project, target)
    @project = project
    @target = target
    @account = Account.find(target.fetch(:account_id))
    @operator = @account.account_users.find(target.fetch(:operator_id))
    @admin = @account.account_users.where(role: :administrator).sole
    @queue = JrcContactCenter::Queue.where(account: @account).find(target.fetch(:queue_id))
  end

  def call
    verify_owned_scope!
    prepare_rule!
    prepare_recording!
    execute_native_effects!
    @target.merge(notification_history: present)
  end

  private

  def verify_owned_scope!
    verify_owned_runtime!
    verify_owned_database!
    raise 'Fresh owned notification account required' unless @account.name == "SYNTHETIC pause #{@project}-notification-history-recordings"

    raise 'Original synthetic agent required' unless @operator.agent? && @operator.user_id.to_s == @target.dig(:manual_task_destination, :assignee_id)
  end

  def verify_owned_runtime!
    expected = { 'GITHUB_ACTIONS' => 'true', 'RUNNER_ENVIRONMENT' => 'github-hosted', 'REDIS_URL' => 'redis://127.0.0.1:6379/15' }
    owned = Rails.env.test? && expected.all? { |key, value| ENV[key] == value }
    raise 'Exclusive native notification runtime required' unless owned
  end

  def verify_owned_database!
    config = ApplicationRecord.connection_db_config
    owned = config.configuration_hash[:host] == '127.0.0.1' && config.database == 'jrc_sd_bc_portal_concurrency_20261025_test' &&
            ApplicationRecord.connection.current_database == config.database && !ApplicationRecord.connection.transaction_open?
    raise 'Exclusive native notification database required' unless owned
  end

  def with_admin(&)
    JrcServiceDesk::NativeExecutionContext.with(account: @account, account_user: @admin, user: @admin.user, &)
  end

  def prepare_rule!
    with_admin do
      policy = JrcContactCenter::AcwPolicy.new(account: @account)
      reason = { code: CODE, name: 'SYNTHETIC notification history', category: 'SYNTHETIC', description: '', order: 0, active: true }
      policy.update!(
        { voice: 180, whatsapp: 180 },
        voice_reason_catalog: [reason], voice_reason_required_queue_ids: [@queue.id.to_s],
        voice_reason_confirmation: true, expected_revision: policy.revision
      )
      @account.reload
      JrcContactCenter::EndingActions::ConfigureRule.new(
        account: @account, member: @admin, input: rule,
        expected_revision: JrcContactCenter::AcwPolicy.new(account: @account).revision
      ).call
      @account.reload
      JrcContactCenter::EndingActions::ActivateRule.new(
        account: @account, member: @admin, rule_code: CODE, request_key: SecureRandom.uuid,
        expected_revision: JrcContactCenter::AcwPolicy.new(account: @account).revision
      ).call
    end
  end

  def rule
    scope = JrcContactCenter::EndingActionQueueScope.where(account: @account, source_queue_id: @queue.id).order(revision: :desc).first!
    destination = @target.fetch(:manual_task_destination)
    attributes = { 'title' => 'SYNTHETIC native notification owner task', 'priority' => 'medium', 'estimated_minutes' => 0,
                   'board_column_id' => destination.fetch(:column_id), 'assignee_id' => @operator.user_id.to_s }
    { 'code' => CODE, 'name' => CODE, 'reason_code' => CODE, 'queue_id' => @queue.id.to_s, 'scope_revision' => scope.integrity_sha256,
      'timing' => 'call_end', 'active' => true, 'execution_mode' => 'agent_confirmation', 'destination_schema_version' => 2,
      'notify_owner' => true, 'conditions' => { 'outcome_codes' => [] },
      'actions' => [{ 'kind' => 'project_task', 'parameters' => {
        'project_id' => destination.fetch(:project_id), 'due_after_days' => nil, 'attributes' => attributes
      } }] }
  end

  def prepare_recording!
    nonce = @account.settings.fetch(JrcContactCenter::SyntheticRecordingsSeed::MARKER).fetch('nonce')
    key = "synthetic-recording-#{nonce}-notification-#{SecureRandom.uuid}"
    stamp = Time.current
    with_admin { create_call!(key, stamp) }
    @qualification = JrcContactCenter::Qualification.find_by!(account: @account, account_user: @operator, call_session: @call)
    create_record!(key, stamp)
    marker = @account.reload.settings.fetch(JrcContactCenter::SyntheticRecordingsSeed::MARKER).deep_dup
    marker.fetch('record_ids') << @record.id
    @account.update!(settings: @account.settings.merge(JrcContactCenter::SyntheticRecordingsSeed::MARKER => marker))
  end

  def create_call!(key, stamp)
    @call = JrcContactCenter::CallSession.create!(
      account: @account, provider: Pabx::Settings::PROVIDER, external_session_id: key, correlation_id: key,
      direction: 'inbound', status: 'connected', started_at: stamp, answered_at: stamp,
      current_unit: @queue.unit, current_queue: @queue
    )
    JrcContactCenter::CallLeg.create!(account: @account, call_session: @call, account_user: @operator, queue: @queue,
                                      direction: 'inbound', status: 'connected', started_at: stamp, answered_at: stamp)
    @call.update!(status: 'ended', ended_at: Time.current)
  end

  def create_record!(key, stamp)
    nonce = @account.settings.fetch(JrcContactCenter::SyntheticRecordingsSeed::MARKER).fetch('nonce')
    @record = TelephonyCallRecord.create!(account: @account, provider: Pabx::Settings::PROVIDER, external_tenant: '8', extension: '1410',
                                          external_unique_id: key, started_at: stamp, synced_at: stamp, direction: 'inbound', status: 'answered',
                                          caller: '551100000001', callee: '1410', duration_seconds: 1, answered_seconds: 1,
                                          has_recording: true, recording_reference: "/var/spool/asterisk/monitor/8/synthetic-#{nonce}.wav")
  end

  def execute_native_effects!
    jobs = [JrcContactCenter::EndingDestinationJob, JrcContactCenter::EndingNotificationJob]
    previous = jobs.index_with(&:queue_adapter)
    jobs.each { |job| job.queue_adapter = ActiveJob::QueueAdapters::TestAdapter.new }
    confirm_and_request!
    JrcContactCenter::EndingActions::ExecuteDestinationAttempt.new(account: @account, attempt_id: @attempt.id).call
    @execution = JrcContactCenter::EndingDestinationExecution.find(@attempt.reload.execution.id)
    @delivery = JrcContactCenter::EndingNotificationDelivery.where(account: @account, execution: @execution).sole
    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: @account, delivery_id: @delivery.id).call
    verify_idempotence!
  ensure
    previous&.each { |job, adapter| job.queue_adapter = adapter }
  end

  def confirm_and_request!
    JrcContactCenter::ConfirmEndingReason.new(account: @account, member: @operator).call(
      @qualification,
      attributes: { reason_code: CODE },
      expected_revision: JrcContactCenter::QualificationDraftRevision.token(@qualification), request_key: SecureRandom.uuid
    )
    origin = JrcContactCenter::EndingActionOrigin.find_by!(account: @account, source_qualification_id: @qualification.id)
    choice = JrcContactCenter::EndingActions::ManualDestinationPreview.new(account: @account, member: @operator, origin: origin).call.sole
    review = {
      'confirmed' => true, 'expected_readiness_id' => choice.fetch('readiness_id'),
      'expected_version_id' => choice.fetch('version_id'), 'expected_rule_sha256' => choice.fetch('rule_sha256')
    }
    @attempt = JrcContactCenter::EndingActions::RequestManualDestination.new(
      account: @account, member: @operator, qualification_id: @qualification.id, origin_id: origin.id,
      rule_code: CODE, destination_kind: 'project_task', request_key: SecureRandom.uuid, review: review
    ).call
  end

  def verify_idempotence!
    raise 'Actual native notification delivery required' unless @delivery.reload.state == 'delivered'

    notice = Notification.find(@delivery.notification_id)
    raise 'Only the native destination owner may receive this notice' unless notice.user_id == @operator.user_id

    JrcContactCenter::EndingActions::ExecuteDestinationAttempt.new(account: @account, attempt_id: @attempt.id).call
    JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: @account, delivery_id: @delivery.id).call
    raise 'A replay created another native effect' unless native_effect_counts == [1, 1, 1]

    raise 'History preparation must preserve independent ACW' unless @qualification.reload.completed_at.nil?
  end

  def native_effect_counts
    [JrcProjects::Task.where(account: @account).count,
     JrcContactCenter::EndingDestinationExecution.where(account: @account).count,
     Notification.where(account: @account, notification_type: :contact_center_ending_action).count]
  end

  def present
    native_history_identity.merge(native_target_identity).merge(native_service_invocation_not_broker_acceptance: true, no_provider_execution: true)
  end

  def native_history_identity
    audit = Audited.audit_class.where(associated: @account, auditable: @delivery,
                                      comment: JrcContactCenter::EndingActions::NativeNotificationAudit::COMMENT).sole
    { recording_id: @record.id.to_s, call_id: @call.external_session_id, call_session_id: @call.id.to_s,
      qualification_id: @qualification.id.to_s, operator_user_id: @operator.user_id.to_s, operator_name: @operator.user.name,
      event_id: "notice:#{audit.id}", occurred_at: audit.created_at.iso8601(6), correlation_id: @execution.effect_key }
  end

  def native_target_identity
    task = JrcProjects::Task.where(account: @account).find(@execution.target_id)
    { task_id: task.id.to_s, project_id: task.project_id.to_s, task_title: task.title,
      execution_id: @execution.id.to_s, notification_id: @delivery.notification_id.to_s }
  end
end
