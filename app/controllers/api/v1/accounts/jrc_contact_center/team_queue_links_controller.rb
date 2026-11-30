# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::TeamQueueLinksController < Api::V1::Accounts::JrcContactCenter::BaseController
  wrap_parameters false
  before_action -> { response.headers['Cache-Control'] = 'no-store' }
  before_action -> { team_queues.authorize! }

  def show
    render json: base_payload.merge(item: team_queues.present(team_queues.team(params[:id])))
  end

  def update
    valid = (request.request_parameters.keys - %w[queue_ids expected_revision]).empty?
    raise JrcContactCenter::OperationError, 'invalid_team_queue_links' unless valid

    item = team_queues.update!(id: params[:id], queue_ids: params[:queue_ids], expected: params[:expected_revision])
    render json: base_payload.merge(item: item)
  end

  def candidates
    record = team_queues.team(params[:id])
    params[:page] = 1 if params[:page].blank?
    params[:per_page] = params.fetch(:per_page, 20).to_i.clamp(1, 20)
    relation = search_records(team_queues.candidates(record), fields: ['name'])
    render json: list_payload(relation) { |queue| team_queues.queue_state(record, queue) }
  end

  private

  def team_queues
    @team_queues ||= JrcContactCenter::TeamQueueLinks.new(context: pundit_user)
  end
end
