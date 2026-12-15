# frozen_string_literal: true

class JrcBemtevi::ScheduleJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    JrcBemtevi::Integration.where(enabled: true, automatic_sync: true).find_each do |integration|
      JrcBemtevi::Synchronization.new(integration).enqueue!(automatic: true)
    end
  end
end
