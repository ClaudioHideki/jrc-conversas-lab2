# frozen_string_literal: true

require 'rails_helper'

# Real committed PostgreSQL, native source/destination authorization and inbox.
# The shared technical origin fixture is not evidence of the public editor/API.
# Enqueue uses the test adapter here; a separate owned Redis probe is required.
RSpec.describe JrcContactCenter::EndingActions::ExecuteNativeNotification do
  self.use_transactional_tests = false
  include_context 'with an owned native ending notification effect'

  let(:command) { described_class.new(account: account, delivery_id: delivery.id) }

  it 'creates the independent prospective receipt with the native successful effect and no inbox effect yet' do
    expect(delivery.state).to eq('pending')
    expect(delivery.attempt_count).to eq(0)
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(delivery.execution_id).to eq(attempt.execution.id)
  end

  it 'keeps one durable receipt when the same native success intent is recorded again' do
    identifier = delivery.id
    Account.transaction do
      2.times { JrcContactCenter::EndingActions::RecordNativeNotificationIntent.call(attempt.reload.outcome) }
    end
    expect(JrcContactCenter::EndingNotificationDelivery.where(account: account).pluck(:id)).to eq([identifier])
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['pending', 0])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'commits the actual native owner inbox, immutable success receipt and closed audit in one transaction' do
    result = command.call.reload
    notice = Notification.where(account: account, notification_type: :contact_center_ending_action).sole
    expect([result.state, result.attempt_count, result.result_code]).to eq(['delivered', 1, 'completed'])
    expect([result.recipient_account_user_id, result.recipient_user_id, result.notification_id]).to eq([recipient.id, recipient_user.id, notice.id])
    expect(notice.primary_actor).to eq(attempt.reload.execution)
    expect(notice.user_id).not_to eq(member.user_id)
    expect(Audited.audit_class.where(auditable: result).sole.audited_changes.fetch('state')).to eq(%w[pending delivered])
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'does not replay the native effect or recreate an inbox notice after delivery and user dismissal' do
    completed = command.call.reload
    revision = completed.lock_version
    Notification.where(account: account, id: completed.notification_id).sole.destroy!
    expect { command.call }.not_to(change { JrcProjects::Task.where(account: account).count })
    JrcContactCenter::EndingNotificationReconcileJob.perform_now(account.id)
    expect(delivery.reload.lock_version).to eq(revision)
    expect(delivery.state).to eq('delivered')
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(delivery.attempt_count).to eq(1)
  end

  it 'revalidates current native recipient access and refuses delivery without falling back to the administrator' do
    delivery
    recipient.update!(jrc_projects_enabled: false)
    command.call
    expect(delivery.reload.state).to eq('blocked')
    expect(delivery.result_code).to eq('authorization_denied')
    expect(delivery.recipient_user_id).to be_nil
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'uses explicit current native rights for the original nonadministrator instead of requiring an administrator label' do
    delivery
    JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: member, role: 'agent', priority: 1, active: true)
    rights = { 'projects.project.view' => true, 'projects.task.view' => true, 'projects.task.create' => true, 'projects.task.assign' => true }
    member.update!(role: :agent, jrc_projects_permissions: rights)
    access = JrcContactCenter::AccessScope.new(user_context: { account: account, account_user: member, user: actor })
    current_source = [access.policy.operate?, access.queues.exists?(queue.id), access.my_call_sessions.exists?(source_call.id)]
    expect(current_source).to eq([true, true, true])
    command.call
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 1])
    expect(delivery.recipient_user_id).to eq(recipient_user.id)
    expect(member.reload.role).to eq('agent')
    expect(member.jrc_projects_permissions).to eq(rights)
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'revalidates the original actor after the destination succeeded and never grants back withdrawn native module access' do
    delivery
    member.update!(role: :agent, jrc_projects_enabled: false)
    command.call
    expect([delivery.reload.state, delivery.attempt_count, delivery.recipient_user_id]).to eq(['blocked', 1, nil])
    expect(member.reload.jrc_projects_enabled).to be(false)
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
  end

  it 'honors the immutable deactivation barrier even when the rule is enabled again before dequeue' do
    delivery
    publish_typed_schema_definition('active' => false)
    publish_typed_schema_definition('active' => true)
    command.call
    expect([delivery.reload.state, delivery.result_code]).to eq(%w[blocked deactivated])
    expect { command.call }.not_to(change { delivery.reload.lock_version })
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
  end

  it 'records inbox failure independently after rollback and preserves the successful destination' do
    delivery
    allow(Notification).to receive(:create!).and_raise(ActiveRecord::RecordInvalid.new(Notification.new))
    command.call
    expect([delivery.reload.state, delivery.result_code, delivery.attempt_count]).to eq(['failed', 'delivery_failure', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'rolls back inbox and receipt if audit persistence fails and does not claim delivery' do
    delivery
    allow(JrcContactCenter::EndingActions::NativeNotificationAudit).to receive(:call)
      .and_raise(ActiveRecord::StatementInvalid, 'SYNTHETIC audit failure')
    expect { command.call }.to raise_error(ActiveRecord::StatementInvalid)
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['pending', 0])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'does not turn an account selector into authority for another account receipt' do
    identifier = delivery.id
    foreign = create(:account)
    expect(described_class.new(account: foreign, delivery_id: identifier).call).to be_nil
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['pending', 0])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(Notification.where(account: foreign)).to be_empty
  end
end
