# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::AudioCatalogRetirement do
  include_context 'with an institutional audio receipt'

  let(:asset) { JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC retirement identity') }
  let(:retirement) do
    expected = JrcContactCenter::AudioAssetRevision.token(asset, version: nil)
    JrcContactCenter::AudioCatalogRetirements.new(context: context).call(asset_id: asset.id, expected: expected, reviewed: true).fetch(:retirement)
  end

  def isolated_sql(&)
    ActiveRecord::Base.transaction(requires_new: true, &)
  end

  def update_retirement(id)
    connection = ActiveRecord::Base.connection
    sql = "UPDATE jrc_contact_center_audio_catalog_retirements SET created_at = created_at WHERE id = #{connection.quote(id)}"
    connection.execute(sql)
  end

  def insert_retirement(values)
    connection = ActiveRecord::Base.connection
    columns = values.keys.map { |name| connection.quote_column_name(name) }.join(', ')
    attributes = values.values.map { |value| connection.quote(value) }.join(', ')
    connection.execute("INSERT INTO jrc_contact_center_audio_catalog_retirements (#{columns}) VALUES (#{attributes})")
  end

  it 'is append-only through both native records and direct PostgreSQL updates or deletes' do
    row = retirement
    expect { row.update!(created_at: 1.minute.ago) }.to raise_error(ActiveRecord::ReadOnlyRecord)
    expect { row.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
    expect { isolated_sql { update_retirement(row.id) } }
      .to raise_error(ActiveRecord::StatementInvalid, /retirement history is immutable/)
    expect { isolated_sql { described_class.where(id: row.id).delete_all } }
      .to raise_error(ActiveRecord::StatementInvalid, /retirement history is immutable/)
    expect(described_class.where(id: row.id).count).to eq(1)
    expect(asset.reload).to be_persisted
  end

  it 'rejects a cross-unit or cross-account identity even when an actor and native IDs are provided' do
    other = create(:account)
    invalid = described_class.new(account: other, unit: unit, audio_asset: asset, created_by: actor, created_at: Time.current)
    expect(invalid).not_to be_valid
    expect(invalid.errors[:audio_asset]).to be_present
    expect(invalid.errors[:created_by]).to be_present
    invalid.account = account
    invalid.unit = units.last
    expect(invalid).not_to be_valid
    expect(invalid.errors[:audio_asset]).to be_present
  end

  it 'rejects a second ledger row for the same audio identity without deleting the first record' do
    original = retirement
    attributes = original.attributes.except('id')
    expect { isolated_sql { insert_retirement(attributes) } }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(described_class.where(audio_asset: asset).pluck(:id)).to eq([original.id])
  end

  it 'enforces actor membership and exact native unit identity even for direct PostgreSQL insertion' do
    original = retirement
    foreign = create(:user, account: create(:account))
    original_attributes = original.attributes.except('id')
    [{ unit_id: units.last.id }, { account_id: create(:account).id }, { created_by_id: foreign.id }].each do |changes|
      values = original_attributes.merge(changes.stringify_keys)
      expect { isolated_sql { insert_retirement(values) } }
        .to raise_error(ActiveRecord::StatementInvalid, /Audio catalogue/)
    end
    expect(described_class.where(audio_asset: asset).pluck(:id)).to eq([original.id])
  end
end
