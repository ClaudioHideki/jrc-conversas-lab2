# frozen_string_literal: true

class JrcBemtevi::SynchronizeJob < ApplicationJob
  queue_as :low

  def perform(integration_id, run_id)
    connection = JrcBemtevi::Integration.find_by(id: integration_id)
    JrcBemtevi::Synchronization.new(connection).perform(run_id) if connection
  end
end
