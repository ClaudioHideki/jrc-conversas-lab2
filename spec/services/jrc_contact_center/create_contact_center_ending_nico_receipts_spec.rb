# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db/migrate/20261214190000_create_contact_center_ending_nico_receipts')

RSpec.describe CreateContactCenterEndingNicoReceipts do
  subject(:migration) { described_class.new }

  include_context 'with native ending execution original evidence'

  it 'verifies an exact repeat without changing settings, grants, rules, pending work or existing immutable history' do
    before = [account.reload.attributes, account.account_users.order(:id).map(&:attributes),
              JrcContactCenter::EndingActionVersion.where(account: account).order(:id).map(&:attributes)]
    expect { migration.up }.not_to(change do
      [JrcContactCenter::EndingNicoInvocation.count, JrcContactCenter::EndingNicoReceipt.count,
       JrcContactCenter::EndingDestinationAttempt.count, JrcContactCenter::EndingDestinationExecution.count]
    end)
    expect([account.reload.attributes, account.account_users.order(:id).map(&:attributes),
            JrcContactCenter::EndingActionVersion.where(account: account).order(:id).map(&:attributes)]).to eq(before)
    expect { JrcContactCenter::EndingDestinationSchemaReceipt.new(ApplicationRecord.connection).verify! }.not_to raise_error
    expect { JrcContactCenter::EndingNicoSchemaReceipt.new(ApplicationRecord.connection).verify! }.not_to raise_error
  end

  it 'preserves the published historical SQL and verifier identities' do
    expect(Digest::SHA256.file(Rails.root.join('db/functions/20261125060000_contact_center_typed_destinations.sql')).hexdigest)
      .to eq('2a1512a700604017b5f62b05d02e7152eb4335e61785775e041ba5bcca142940')
    expect(Digest::SHA256.file(Rails.root.join(described_class::LEGACY)).hexdigest)
      .to eq('c9a18646d496cc2ec06605dfaaa81290ad5ea030419dc10fe170d00015899f7b')
    described_class::SOURCES.each do |path, expected|
      expect(Digest::SHA256.file(Rails.root.join(path)).hexdigest).to eq(expected)
    end
  end

  it 'refuses a missing Nico immutable trigger instead of restamping or repairing a partial installation' do
    expect do
      ApplicationRecord.transaction(requires_new: true) do
        ApplicationRecord.connection.execute(
          'DROP TRIGGER cc_ending_nico_receipt_immutable ON jrc_contact_center_ending_nico_receipts'
        )
        migration.up
      end
    end.to raise_error(ActiveRecord::MigrationError, /Incomplete or unknown ending Nico schema/)
  end

  it 'refuses a changed new receipt marker without silently legitimizing it' do
    expect do
      ApplicationRecord.transaction(requires_new: true) do
        ApplicationRecord.connection.change_table_comment(:jrc_contact_center_ending_nico_receipts, 'SYNTHETIC unknown Nico history')
        migration.up
      end
    end.to raise_error(ActiveRecord::MigrationError, /Unexpected ending Nico receipt schema/)
  end

  it 'refuses tampering with the retained typed destination checks as well as its own new tables' do
    expect do
      ApplicationRecord.transaction(requires_new: true) do
        ApplicationRecord.connection.remove_check_constraint(:jrc_contact_center_ending_destination_attempts, name: 'cc_typed_attempt_operation')
        migration.up
      end
    end.to raise_error(ActiveRecord::MigrationError, /Unexpected typed ending history/)
  end

  it 'refuses a removed composite account boundary without altering other references' do
    expect do
      ApplicationRecord.transaction(requires_new: true) do
        ApplicationRecord.connection.remove_foreign_key(:jrc_contact_center_ending_nico_receipts, name: 'cc_nico_receipt_invocation_fk')
        migration.up
      end
    end.to raise_error(ActiveRecord::MigrationError, /Incomplete or unknown ending Nico schema/)
  end

  it 'keeps an ordinary rollback from deleting newly captured Nico history' do
    expect { migration.down }.to raise_error(ActiveRecord::IrreversibleMigration)
    expect(ApplicationRecord.connection.table_exists?(:jrc_contact_center_ending_nico_invocations)).to be(true)
    expect(ApplicationRecord.connection.table_exists?(:jrc_contact_center_ending_nico_receipts)).to be(true)
  end
end
