# frozen_string_literal: true

# Current local queue intent only. No presence or absence here proves the provider's applied configuration.
class JrcContactCenter::AudioQueueUsages
  attr_reader :asset

  def initialize(context:, asset_id:)
    @library = JrcContactCenter::AudioLibraryAccess.new(context: context)
    @asset = @library.asset(asset_id)
  end

  def relation
    key = JrcContactCenter::QueueAudioBindingState::KEY
    @library.scope.queues.where(unit_id: asset.unit_id)
            .where("settings -> ? ->> 'status' = 'linked' AND settings -> ? -> 'audio_reference' ->> 'asset_id' = ?",
                   key, key, asset.id.to_s)
  end

  def present(queue)
    binding = JrcContactCenter::QueueAudioBindingState.new(queue: queue).call
    { queue_id: queue.id.to_s, queue_name: queue.name, unit_id: queue.unit_id.to_s,
      queue_revision: JrcContactCenter::ConfigurationRevision.token(queue),
      binding: binding, local_only: true, provider_applied: false, external_impact: 'unknown' }
  end
end
