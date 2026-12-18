# frozen_string_literal: true

# An append-only catalogue decision. No audio identity, version, blob or reference is removed.
class JrcContactCenter::AudioCatalogRetirement < JrcContactCenter::ApplicationRecord
  include JrcContactCenter::AdministrativeAuditable

  belongs_to :unit, class_name: 'JrcContactCenter::Unit'
  belongs_to :audio_asset, class_name: 'JrcContactCenter::AudioAsset'
  belongs_to :created_by, class_name: 'User'
  validate :native_origin

  def readonly?
    persisted?
  end

  private

  def native_origin
    valid = audio_asset && audio_asset.account_id == account_id && audio_asset.unit_id == unit_id
    errors.add(:audio_asset, :invalid) unless valid
    errors.add(:created_by, :invalid) unless AccountUser.exists?(account_id: account_id, user_id: created_by_id)
  end
end
