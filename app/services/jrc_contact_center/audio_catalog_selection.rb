# frozen_string_literal: true

# Native writers supply the current reference of that exact queue or IVR node.
# No client-provided retention flag or historical reference grants a new selection.
class JrcContactCenter::AudioCatalogSelection
  FIELDS = %w[asset_id version_id sha256].freeze

  def initialize(context:, unit_id:)
    @library = JrcContactCenter::AudioLibraryAccess.new(context: context)
    @unit_id = unit_id
  end

  def call(selections)
    @library.transaction do
      unit = @library.unit(@unit_id)
      retired = retired_assets(unit, selections)
      invalid = selections.any? do |selection|
        retired.include?(selection.fetch(:reference).fetch('asset_id')) && !retained?(selection)
      end
      raise JrcContactCenter::OperationError.new('institutional_audio_retired', status: :conflict) if invalid
    end
  end

  private

  def retired_assets(unit, selections)
    ids = selections.map { |selection| selection.fetch(:reference).fetch('asset_id') }.uniq
    raise ActiveRecord::RecordNotFound unless @library.assets.where(unit: unit, id: ids).count == ids.length

    JrcContactCenter::AudioCatalogRetirement.where(account: @library.account, unit_id: unit.id, audio_asset_id: ids)
                                            .pluck(:audio_asset_id).map(&:to_s)
  end

  def retained?(selection)
    previous = selection[:previous]
    previous.is_a?(Hash) && previous.slice(*FIELDS) == selection.fetch(:reference).slice(*FIELDS)
  end
end
