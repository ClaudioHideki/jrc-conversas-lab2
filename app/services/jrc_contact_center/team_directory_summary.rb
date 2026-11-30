# frozen_string_literal: true

class JrcContactCenter::TeamDirectorySummary
  def initialize(context:)
    @account = context.fetch(:account)
    @supervisions = JrcContactCenter::TeamSupervisions.new(context: context)
    @team_queues = JrcContactCenter::TeamQueueLinks.new(context: context)
  end

  def append_summaries(payload, include_roster:)
    append_roster_counts(payload.fetch(:items)) if include_roster
    append_supervision_summaries(payload)
    append_queue_summaries(payload)
  end

  private

  # Native team membership is shared with other modules. It is never a count of
  # eligible Call Center agents or a relationship between a team and a queue.
  def append_roster_counts(rows)
    ids = @account.teams.where(id: rows.pluck(:id)).select(:id)
    counts = TeamMember.where(team_id: ids).group(:team_id).count
    rows.each { |row| row[:native_member_count] = counts.fetch(row.fetch(:id), 0) }
  end

  def append_supervision_summaries(payload)
    @supervisions.append_summaries(payload)
  rescue Pundit::NotAuthorizedError
    # Listing teams requires configure; supervisory metadata retains its
    # independent native administration and corporate-coverage authorization.
    payload
  end

  def append_queue_summaries(payload)
    @team_queues.append_summaries(payload)
  rescue Pundit::NotAuthorizedError
    payload
  end
end
