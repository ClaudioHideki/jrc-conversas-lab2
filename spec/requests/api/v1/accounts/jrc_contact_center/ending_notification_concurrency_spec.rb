# frozen_string_literal: true

require 'rails_helper'
require 'timeout'

# Actual committed PostgreSQL sessions and observed lock waits, not mocked
# authority/persistence. This does not prove a Sidekiq dequeue or an external channel.
RSpec.describe 'Independent ending notification under native PostgreSQL contention' do
  self.use_transactional_tests = false
  include_context 'with an owned native ending notification effect'

  let(:notice_workers) { [] }
  let(:worker_ready) { Queue.new }
  let(:worker_results) { Queue.new }

  after { notice_workers.each { |worker| raise 'Native notice worker did not finish' unless worker.join(25) } }

  def start_notice_worker
    account_id = account.id
    delivery_id = delivery.id
    notice_workers << Thread.new do
      ApplicationRecord.connection_pool.with_connection do |connection|
        connection.execute("SET lock_timeout = '12s'; SET statement_timeout = '20s'")
        worker_ready << connection.select_value('SELECT pg_backend_pid()').to_i
        row = JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: Account.find(account_id), delivery_id: delivery_id).call
        worker_results << notice_result(row)
      rescue StandardError => e
        worker_results << { error_class: e.class.name }
      ensure
        connection.execute('RESET lock_timeout; RESET statement_timeout')
      end
    end
  end

  def notice_result(row)
    { id: row&.id, state: row&.state }
  end

  def require_real_waiters(count)
    pids = Timeout.timeout(6) { Array.new(count) { worker_ready.pop } }
    raise 'Distinct owned PostgreSQL sessions required' unless pids.uniq.size == count && pids.all?(&:positive?)

    Timeout.timeout(6) do
      loop do
        waiting = ApplicationRecord.connection.select_value(
          "SELECT count(*) FROM pg_stat_activity WHERE pid IN (#{pids.join(',')}) AND wait_event_type = 'Lock'"
        ).to_i
        break if waiting == count

        sleep 0.025
      end
    end
    pids
  end

  def joined_results(count)
    notice_workers.each { |worker| raise 'Native notice worker timeout' unless worker.join(25) }
    Timeout.timeout(3) { Array.new(count) { worker_results.pop } }
  end

  it 'commits one notice and one immutable delivery despite two actual workers waiting for the same account' do
    identifier = delivery.id
    observed = nil
    account.with_lock do
      2.times { start_notice_worker }
      observed = require_real_waiters(2)
    end
    results = joined_results(2)
    expect(observed.uniq.size).to eq(2)
    expect(results).to eq([{ id: identifier, state: 'delivered' }, { id: identifier, state: 'delivered' }])
    expect([delivery.reload.state, delivery.attempt_count]).to eq(['delivered', 1])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action).count).to eq(1)
    expect(Audited.audit_class.where(auditable: delivery).count).to eq(1)
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
    expect(JrcContactCenter::EndingDestinationExecution.where(account: account).count).to eq(1)
  end

  it 'rereads a real reassigned target after waiting for its row instead of notifying the prior owner' do
    delivery
    next_user = create(:user, account: account, role: :agent)
    next_member = account.account_users.find_by!(user: next_user)
    next_member.update!(jrc_projects_enabled: true, jrc_projects_permissions: { 'projects.project.view' => true, 'projects.task.view' => true })
    task = JrcProjects::Task.where(account: account).sole
    JrcProjects::ProjectMember.create!(account: account, project_id: task.project_id, user: next_user, role: 'viewer')
    task.with_lock do
      start_notice_worker
      require_real_waiters(1)
      # Controlled synthetic assignment mutation with native validation/FKs.
      # This proves reload after contention, not the separate Task update API.
      task.update!(assignee_id: next_user.id)
    end
    results = joined_results(1)
    expect(results).to eq([{ id: delivery.id, state: 'delivered' }])
    expect(delivery.reload.recipient_user_id).to eq(next_user.id)
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action).sole.user_id).to eq(next_user.id)
    expect(Notification.where(account: account, user: recipient_user, notification_type: :contact_center_ending_action)).to be_empty
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'revalidates original eligibility after a real wait and preserves the already successful destination on refusal' do
    delivery
    account.with_lock do
      start_notice_worker
      require_real_waiters(1)
      JrcContactCenter::AccessGrant.find_by!(account: account, account_user: member).update!(eligible: false)
    end
    results = joined_results(1)
    expect(results).to eq([{ id: delivery.id, state: 'blocked' }])
    expect([delivery.reload.state, delivery.recipient_user_id]).to eq(['blocked', nil])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end
end
