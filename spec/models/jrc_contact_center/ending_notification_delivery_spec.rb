# frozen_string_literal: true

require 'rails_helper'

# Actual owned PostgreSQL constraints. Every intentionally refused mutation is
# isolated in a savepoint; no production trigger/FK is disabled or removed.
RSpec.describe JrcContactCenter::EndingNotificationDelivery do
  self.use_transactional_tests = false
  include_context 'with an owned native ending notification effect'

  def refused_notification_mutation(&)
    ApplicationRecord.transaction(requires_new: true, &)
  end

  # Direct SQL is intentional: these examples prove the database trigger,
  # including writes that bypass ActiveRecord validations and callbacks.
  def write_notification_columns(row, values)
    connection = described_class.connection
    columns = values.map { |key, value| "#{connection.quote_column_name(key)} = #{connection.quote(value)}" }.join(', ')
    table = connection.quote_table_name(described_class.table_name)
    connection.execute("UPDATE #{table} SET #{columns} WHERE id = #{connection.quote(row.id)}")
  end

  it 'retains the composite native execution scope and no live inbox or user foreign key' do
    keys = described_class.connection.foreign_keys(described_class.table_name)
    execution = keys.find { |key| key.name == 'cc_ending_notification_execution_fk' }
    expect(execution.column).to eq(%w[execution_id account_id])
    expect(execution.primary_key).to eq(%w[id account_id])
    expect(execution.deferrable).to eq(:deferred)
    expect(keys.map(&:to_table)).to contain_exactly('jrc_contact_center_ending_destination_executions',
                                                    'jrc_contact_center_ending_scope_accounts')
    expect(described_class.connection.indexes(described_class.table_name))
      .to include(have_attributes(name: 'cc_ending_notification_once', unique: true, columns: %w[account_id execution_id]))
  end

  it 'dispatches the newly committed pending receipt without waiting for an update' do
    adapter = JrcContactCenter::EndingNotificationJob.queue_adapter
    previous = adapter.enqueued_jobs.length
    row = delivery
    enqueued = adapter.enqueued_jobs.drop(previous)
    expect(enqueued.map { |job| job.values_at(:job, :args) }).to eq([[JrcContactCenter::EndingNotificationJob, [account.id, row.id]]])
    expect(delivery.reload.state).to eq('pending')
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'rejects a second intent for the same actually successful native execution' do
    row = delivery
    expect do
      refused_notification_mutation do
        described_class.create!(account: account, execution_id: row.execution_id)
      end
    end.to raise_error(ActiveRecord::RecordNotUnique)
    expect(described_class.where(account: account).pluck(:id)).to eq([row.id])
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'refuses erasure or retargeting of a durable pending receipt' do
    row = delivery
    before = row.attributes
    expect { refused_notification_mutation { described_class.where(id: row.id).delete_all } }
      .to raise_error(ActiveRecord::StatementInvalid, /receipt is immutable/)
    expect { refused_notification_mutation { write_notification_columns(row, execution_id: row.execution_id + 1) } }
      .to raise_error(ActiveRecord::StatementInvalid, /context or terminal receipt is immutable/)
    expect(row.reload.attributes).to eq(before)
  end

  it 'refuses a claimed delivered state without the exact native inbox and recipient' do
    row = delivery
    expect do
      refused_notification_mutation do
        write_notification_columns(row, state: 'delivered', result_code: 'completed', attempt_count: 1,
                                        lock_version: 1, last_attempted_at: Time.current, delivered_at: Time.current)
      end
    end.to raise_error(ActiveRecord::StatementInvalid)
    expect([row.reload.state, row.lock_version, row.attempt_count]).to eq(['pending', 0, 0])
    expect(Notification.where(account: account, notification_type: :contact_center_ending_action)).to be_empty
  end

  it 'refuses SQL alteration of a delivered success even after the native inbox was dismissed' do
    row = JrcContactCenter::EndingActions::ExecuteNativeNotification.new(account: account, delivery_id: delivery.id).call.reload
    Notification.where(account: account, id: row.notification_id).sole.destroy!
    before = row.attributes
    expect do
      refused_notification_mutation { write_notification_columns(row, state: 'pending', lock_version: row.lock_version + 1) }
    end.to raise_error(ActiveRecord::StatementInvalid, /context or terminal receipt is immutable/)
    expect(row.reload.attributes).to eq(before)
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
  end

  it 'preserves existing native account-retirement refusal and the notification receipt' do
    row = delivery
    before = row.attributes
    expect { refused_notification_mutation { account.destroy! } }.to raise_error(ActiveRecord::InvalidForeignKey, /jrc_contact_center_/)
    expect(Account.exists?(account.id)).to be true
    expect(row.reload.attributes).to eq(before)
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end

  it 'leaves notification history intact when an unrelated empty synthetic account is retired' do
    row = delivery
    before = row.attributes
    other = create(:account)
    identifier = other.id
    other.delete
    expect(Account.exists?(identifier)).to be false
    expect(row.reload.attributes).to eq(before)
    expect(attempt.reload.outcome.outcome).to eq('succeeded')
    expect(JrcProjects::Task.where(account: account).count).to eq(1)
  end
end
