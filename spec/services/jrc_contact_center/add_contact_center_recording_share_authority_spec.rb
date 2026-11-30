require 'rails_helper'
require Rails.root.join('db/migrate/20261130153000_add_contact_center_recording_share_authority')

RSpec.describe AddContactCenterRecordingShareAuthority, type: :model do
  let(:connection) { ActiveRecord::Base.connection }
  let(:migration) { described_class.new }
  let(:table) { described_class::TABLE }
  let(:account) { create(:account) }
  let(:user) { create(:user, :contact_center_eligible, account: account) }
  let(:member) { account.account_users.find_by!(user: user) }
  let(:grant) { JrcContactCenter::AccessGrant.find_by!(account_user: member) }
  let(:share) { described_class::SHARE_CAPABILITY }

  before do
    databases = %w[jrc_sd_bc_portal_concurrency_20261025_test jrc_cc_access_schema_reload_synthetic]
    owned = Rails.env.test? && ENV['POSTGRES_HOST'] == '127.0.0.1' && databases.include?(connection.current_database)
    raise 'Owned synthetic migration database required' unless owned
  end

  def replace_constraint(field, capabilities, validate: true)
    entries = capabilities.map { |capability| "#{connection.quote(capability)}::text" }.join(', ')
    name = "cc_access_#{field}_known"
    connection.remove_check_constraint(table, name: name)
    connection.add_check_constraint(table, "#{field} <@ ARRAY[#{entries}]", name: name, validate: validate)
  end

  def legacy_constraints
    described_class::FIELDS.each { |field| replace_constraint(field, described_class::LEGACY_CAPABILITIES) }
  end

  def definitions
    connection.check_constraints(table).to_h { |constraint| [constraint.name, [constraint.expression, constraint.validate?]] }
  end

  def force_capability_value(field, value)
    sql = "UPDATE #{connection.quote_table_name(table)} SET #{connection.quote_column_name(field)} = " \
          "ARRAY[#{connection.quote(value)}]::text[] WHERE id = #{Integer(grant.id)}"
    connection.execute(sql)
  end

  it 'accepts the migrated or schema-reloaded checkpoint without manufacturing grants' do
    previous = definitions
    rows = JrcContactCenter::AccessGrant.order(:id).map(&:attributes)
    migration.up
    expect(definitions).to eq(previous)
    expect(JrcContactCenter::AccessGrant.order(:id).map(&:attributes)).to eq(rows)
    expect(definitions.fetch('cc_access_allowed_known').first).to include(share)
    expect(definitions.fetch('cc_access_denied_known').first).to include(share)
  end

  it 'upgrades populated fourteen-right grants atomically without changing eligibility, denials, teams or audit' do
    grant.update!(eligible: false, allowed: ['jrc_contact_center_publish'], denied: ['jrc_contact_center_recordings_download'])
    team = create(:team, account: account)
    JrcContactCenter::AccessGrant.create!(account: account, team: team, allowed: ['jrc_contact_center_operate'])
    legacy_constraints
    previous = JrcContactCenter::AccessGrant.order(:id).map(&:attributes)
    audits = Audited.audit_class.count
    migration.up
    migration.up
    expect(JrcContactCenter::AccessGrant.order(:id).map(&:attributes)).to eq(previous)
    expect(Audited.audit_class.count).to eq(audits)
    expect(connection.foreign_keys(table).length).to eq(3)
    expect(definitions.length).to eq(4)
    expect(grant.reload.allowed).not_to include(share)
  end

  %w[allowed denied].each do |field|
    it "admits explicit #{field} share only after upgrade while rejecting unknown SQL rights" do
      grant
      legacy_constraints
      expect do
        connection.transaction(requires_new: true) { force_capability_value(field, share) }
      end.to raise_error(ActiveRecord::StatementInvalid)
      migration.up
      grant.reload.update!(field => [share])
      expect(grant.reload.public_send(field)).to eq([share])
      expect do
        connection.transaction(requires_new: true) { force_capability_value(field, 'unregistered_share_grant') }
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  it 'refuses an unknown expansion without modifying either constraint or stored grants' do
    replace_constraint('allowed', described_class::LEGACY_CAPABILITIES + ['unregistered_share_grant'])
    previous = definitions
    expect { migration.up }.to raise_error(ActiveRecord::MigrationError, /Unexpected access constraints/)
    expect(definitions).to eq(previous)
  end

  it 'refuses an unvalidated known constraint instead of presenting it as a proved boundary' do
    replace_constraint('denied', described_class::LEGACY_CAPABILITIES, validate: false)
    previous = definitions
    expect { migration.up }.to raise_error(ActiveRecord::MigrationError, /Unexpected access constraints/)
    expect(definitions).to eq(previous)
  end

  it 'rolls back the first constraint replacement if the second replacement fails' do
    grant
    legacy_constraints
    previous = definitions
    rows = JrcContactCenter::AccessGrant.order(:id).map(&:attributes)
    first_applied = false
    allow(connection).to receive(:add_check_constraint).and_wrap_original do |original, *args, **options|
      if options[:name] == 'cc_access_denied_known'
        first_applied = definitions.fetch('cc_access_allowed_known').first.include?(share)
        raise ActiveRecord::MigrationError, 'SYNTHETIC share-constraint failure'
      end
      original.call(*args, **options)
    end
    expect { migration.up }.to raise_error(ActiveRecord::MigrationError, /SYNTHETIC share-constraint failure/)
    expect(first_applied).to be(true)
    expect(definitions).to eq(previous)
    expect(JrcContactCenter::AccessGrant.order(:id).map(&:attributes)).to eq(rows)
  end

  it 'refuses rollback without removing explicit sharing grants or denials' do
    grant.update!(allowed: [share], denied: [share])
    previous = grant.attributes
    expect { migration.down }.to raise_error(ActiveRecord::IrreversibleMigration)
    expect(grant.reload.attributes).to eq(previous)
  end
end
