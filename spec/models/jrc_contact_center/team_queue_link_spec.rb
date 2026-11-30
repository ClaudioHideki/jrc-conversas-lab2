require 'rails_helper'

RSpec.describe JrcContactCenter::TeamQueueLink do
  let(:account) { create(:account) }
  let(:team) { create(:team, account: account) }
  let(:unit) { JrcContactCenter::Unit.create!(account: account, code: 'UNIT', name: 'SYNTHETIC unit', kind: 'sac') }
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'QUEUE', name: 'SYNTHETIC queue') }

  # Intentionally exercise native constraints without model validation.
  def insert_native_link(values)
    connection = described_class.connection
    columns = values.keys.map { |key| connection.quote_column_name(key) }.join(', ')
    data = values.values.map { |value| connection.quote(value) }.join(', ')
    connection.execute("INSERT INTO #{connection.quote_table_name(described_class.table_name)} (#{columns}) VALUES (#{data})")
  end

  it 'enforces account isolation in PostgreSQL when model validation is bypassed' do
    foreign_team = create(:team)
    values = { account_id: account.id, team_id: foreign_team.id, queue_id: queue.id, created_at: Time.current, updated_at: Time.current }
    expect { insert_native_link(values) }.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it 'enforces the account boundary for a queue independently of the team boundary' do
    foreign_team = create(:team)
    values = { account_id: foreign_team.account_id, team_id: foreign_team.id, queue_id: queue.id,
               created_at: Time.current, updated_at: Time.current }
    expect { insert_native_link(values) }.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it 'enforces a unique explicit team queue pair in PostgreSQL' do
    described_class.create!(account: account, team: team, queue: queue)
    values = { account_id: account.id, team_id: team.id, queue_id: queue.id, created_at: Time.current, updated_at: Time.current }
    expect { insert_native_link(values) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
