# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::QueuesController < Api::V1::Accounts::JrcContactCenter::BaseController
  RESERVED_SETTINGS = [JrcContactCenter::QueueCalendarState::KEY, JrcContactCenter::QueueAudioBindingState::KEY].freeze

  def index
    response.headers['Cache-Control'] = 'no-store'
    authorize_contact_center!
    queues = search_records(contact_center_access.queues).includes(:unit).order(:name, :id)
    queues = queues.where(unit_id: params[:unit_id]) if params[:unit_id].present?
    payload = list_payload(queues) { |queue| serialize(queue) }
    append_membership_summaries(payload.fetch(:items))
    render json: payload
  end

  def show
    response.headers['Cache-Control'] = 'no-store'
    authorize_contact_center!(:access?)
    queue = contact_center_access.queues.find(params[:id])
    item = serialize(queue)
    append_membership_summaries([item])
    render json: base_payload.merge(item: item)
  end

  def create
    authorize_contact_center!(:configure?)
    queue = configuration_write.create!(JrcContactCenter::Queue) { queue_params }
    render json: base_payload.merge(item: serialize(queue)), status: :created
  end

  def update
    authorize_contact_center!(:configure?)
    queue = configuration_write.update!(contact_center_access.queues, params[:id], **configuration_revision_options) { queue_params }
    render json: base_payload.merge(item: serialize(queue))
  end

  private

  def append_membership_summaries(items)
    summaries = JrcContactCenter::QueueMembershipSummary.new(access: contact_center_access).call(items.pluck('id'))
    items.each { |item| item.merge!(summaries.fetch(item.fetch('id'), {})) }
  end

  def queue_params
    permitted = params.require(:queue).permit(:unit_id, :code, :name, :external_ref, :service_kind, :strategy, :status,
                                              :max_wait_seconds, :active_from, :active_until, settings: {})
    contact_center_access.units.find(permitted[:unit_id]) if permitted[:unit_id].present?
    settings = permitted[:settings].to_h
    validate_calendar_settings!(settings)
    validate_audio_settings!(settings)
    if action_name == 'update' && permitted.key?(:settings)
      current = contact_center_access.queues.find(params[:id]).settings
      permitted[:settings] = settings.merge(current.slice(*RESERVED_SETTINGS))
    end
    permitted
  end

  def serialize(queue)
    queue.as_json(only: %i[id unit_id code name external_ref service_kind strategy status max_wait_seconds active_from active_until settings])
         .merge('settings' => queue.settings.except(*RESERVED_SETTINGS),
                'unit_name' => queue.unit.name, 'revision' => JrcContactCenter::ConfigurationRevision.token(queue))
  end

  def validate_audio_settings!(settings)
    return unless settings.key?(JrcContactCenter::QueueAudioBindingState::KEY)

    raise JrcContactCenter::OperationError, 'queue_audio_requires_typed_configuration'
  end

  def validate_calendar_settings!(settings)
    return unless settings.key?(JrcContactCenter::QueueCalendarState::KEY)

    raise JrcContactCenter::OperationError, 'calendar_requires_typed_configuration'
  end
end
