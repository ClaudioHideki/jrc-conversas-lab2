# frozen_string_literal: true

require 'timeout'

# One authorized revision and one call. Only a trusted transport may supply
# an inventory, an event stream and a dispatcher. Browser rehearsals use no transport.
class JrcContactCenter::IvrQueueDispatch
  def initialize(graph:, account_id:, queues:, inventory:, now:)
    @graph = graph
    @account_id = account_id
    @queues = queues
    @inventory = inventory
    @now = now
  end

  def call(digits:, at:, transport: nil, call_id: nil)
    result = JrcContactCenter::IvrSimulator.new(graph: @graph).call(input: digits, at: at)
    return result unless result[:outcome] == 'queue_destination'

    queue = @queues.find do |row|
      row.id.to_s == result[:queue_id] && row.account_id == @account_id && row.unit_id.to_s == @graph.unit_id
    end
    return result.merge(dispatch: 'inactive') unless available?(queue)
    return result.merge(dispatch: 'inventory_required') unless @inventory[:status] == 'ok'

    destination = destination_for(queue)
    return result.merge(dispatch: 'unmapped') unless destination

    preview = result.merge(dispatch: 'ready', destination: destination)
    return preview unless transport

    raise ArgumentError unless call_id.is_a?(String) && call_id.match?(/\A[\w-]{1,100}\z/)

    deliver(preview, transport, call_id)
  end

  private

  def available?(queue)
    queue && queue.status == 'active' && queue.service_kind == 'voice' &&
      (!queue.active_from || queue.active_from <= @now) && (!queue.active_until || @now < queue.active_until)
  end

  def destination_for(queue)
    id = /\Abrd:queue:([1-9]\d{0,14})\z/.match(queue.external_ref.to_s)&.[](1)
    return unless id

    matches = @inventory.fetch(:queues).select { |item| item[:id] == id }
    matches.first.slice(:id, :name) if matches.one?
  end

  # The adapter must atomically deduplicate by account and call, including
  # uncertain results. Acknowledging a command is not proof of human answer.
  def deliver(preview, transport, call_id)
    response = transport.transfer_once(account_id: @account_id, call_id: call_id, unit_id: @graph.unit_id,
                                       queue_id: preview.fetch(:queue_id), provider_queue_id: preview.dig(:destination, :id))
    status = %w[accepted rejected duplicate].include?(response) ? response : 'unknown'
    preview.merge(dispatch: status, local_only: false, provider_applied: nil)
  rescue Timeout::Error, IOError
    preview.merge(dispatch: 'unknown', local_only: false, provider_applied: nil)
  end
end
