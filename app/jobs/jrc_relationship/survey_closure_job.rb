class JrcRelationship::SurveyClosureJob < ApplicationJob
  queue_as :default

  def perform(source_type, source_id, cycle_key, event_id = nil)
    raise ArgumentError, 'Unsupported survey source' unless JrcRelationship::SurveySource::TYPES.include?(source_type)

    source = source_type.constantize.find_by(id: source_id)
    return unless source
    if event_id
      event = source.ticket_events.find_by(id: event_id) if source.is_a?(JrcServiceDesk::Ticket)
      return JrcRelationship::SurveyEngine.evaluate_service_desk_closure(event) if event

      return
    end

    JrcRelationship::SurveyEngine.evaluate_event(source: source, cycle_key: cycle_key, event: 'closure')
  end
end
