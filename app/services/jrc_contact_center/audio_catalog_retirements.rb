# frozen_string_literal: true

# Reuses current configure authority, unit scope, native CAS and the account transaction.
class JrcContactCenter::AudioCatalogRetirements
  def initialize(context:)
    @context = context.slice(:account, :account_user, :user)
    @library = JrcContactCenter::AudioLibraryAccess.new(context: @context)
  end

  def call(asset_id:, expected:, reviewed:)
    raise JrcContactCenter::OperationError, 'institutional_audio_retirement_review_required' unless reviewed == true

    @library.transaction do
      JrcServiceDesk::NativeExecutionContext.with(account: @library.account, account_user: @library.member, user: @library.actor) do
        asset = @library.asset(asset_id).lock!
        JrcContactCenter::AudioAssetRevision.check!(asset, version: @library.latest(asset), expected: expected)
        retirement = asset.catalog_retirement
        replayed = retirement.present?
        retirement ||= JrcContactCenter::AudioCatalogRetirement.create!(
          account: @library.account, unit_id: asset.unit_id, audio_asset: asset, created_by: @library.actor, created_at: Time.current
        )
        { asset: asset.reload, retirement: retirement, replayed: replayed }
      end
    end
  end

  def call_many(unit_id:, items:, reviewed:)
    raise JrcContactCenter::OperationError, 'institutional_audio_retirement_review_required' unless reviewed == true

    @library.transaction do
      unit = @library.unit(unit_id)
      entries = collection!(items)
      ids = entries.pluck('audio_asset_id')
      records = @library.assets.where(unit: unit, id: ids).order(:id).lock.to_a
      raise ActiveRecord::RecordNotFound unless records.length == ids.length

      entries.map do |entry|
        call(asset_id: entry.fetch('audio_asset_id'), expected: entry.fetch('expected_revision'), reviewed: true)
      end
    end
  end

  private

  def collection!(items)
    valid = items.is_a?(Array) && items.length.between?(1, JrcContactCenter::AudioMoveInput::MAX_ENTRIES)
    raise JrcContactCenter::OperationError, 'invalid_institutional_audio' unless valid

    items.each { |item| validate_entry!(item) }
    raise JrcContactCenter::OperationError, 'invalid_institutional_audio' unless items.pluck('audio_asset_id').uniq.length == items.length

    items
  end

  def validate_entry!(item)
    valid = item.is_a?(Hash) && item.keys.sort == %w[audio_asset_id expected_revision]
    valid &&= item['audio_asset_id'].is_a?(String) && item['expected_revision'].is_a?(String)
    valid &&= item['expected_revision'].match?(/\A[0-9a-f]{64}\z/)
    raise JrcContactCenter::OperationError, 'invalid_institutional_audio' unless valid

    @library.identifier!(item.fetch('audio_asset_id'))
  end
end
