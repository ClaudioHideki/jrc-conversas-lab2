# frozen_string_literal: true

class Api::V1::Accounts::JrcContactCenter::IvrDraftsController < Api::V1::Accounts::JrcContactCenter::BaseController
  before_action :authorize_drafts!

  def index
    result = JrcContactCenter::IvrDraftQuery.new(scope: draft_scope, params: params).call
    render json: base_payload.merge(items: result[:rows].map { |row| JrcContactCenter::IvrDraftPresentation.summary(row) }, meta: result[:meta])
  end

  def show
    draft = draft_scope.find!(params[:id])
    render json: base_payload.merge(item: present(draft, draft.latest_version))
  end

  def create
    write_draft
  end

  def update
    draft = draft_scope.find!(params[:id])
    unit = params.require(:ivr_draft)[:unit_id]
    raise JrcContactCenter::OperationError, 'ivr_unit_is_immutable' if unit.present? && unit.to_s != draft.unit_id.to_s

    write_draft(id: draft.id)
  end

  def local_restoration
    result = JrcContactCenter::IvrLocalRestoration.new(context: pundit_user).call(id: params[:id], input: local_restoration_input)
    render json: base_payload.merge(
      item: present(result[:draft], result[:version]), replayed: result[:replayed],
      latest_revision: result[:latest_revision], local_restoration: result[:local_restoration]
    ), status: (result[:replayed] ? :ok : :created)
  end

  def versions
    draft = draft_scope.find!(params[:id])
    relation = draft.versions.where(account: Current.account).order(revision: :desc)
    page = history_page
    total = relation.count
    render json: base_payload.merge(items: relation.offset((page - 1) * 20).limit(20).map { |row| present(draft, row, include_definition: false) },
                                    meta: { page: page, per_page: 20, total: total, pages: (total.to_f / 20).ceil })
  end

  def version
    draft = draft_scope.find!(params[:id])
    render json: base_payload.merge(item: present(draft, selected_version(draft)))
  end

  def export
    draft = draft_scope.find!(params[:id])
    row = selected_version(draft)
    response.headers['X-JRC-IVR-Revision'] = row.revision.to_s
    send_data JSON.pretty_generate(row.definition),
              type: 'application/json', filename: "ura-local-#{draft.id}-v#{row.revision}.json", disposition: 'attachment'
  end

  def preview
    source = params.require(:ivr_preview)
    request = source.permit(:unit_id, :dtmf, definition: {})
    graph = JrcContactCenter::IvrGraph.new(request[:definition].to_h, access: draft_scope.access, unit_id: request[:unit_id],
                                                                      origin_draft_id: source[:origin_draft_id])
    result = JrcContactCenter::IvrSimulator.new(graph: graph).call(input: request[:dtmf], at: simulation_instant(source))
    render json: base_payload.merge(simulation: result)
  end

  def brd_plan
    response.headers['Cache-Control'] = 'no-store'
    draft = draft_scope.find!(params[:id])
    row = selected_version(draft)
    graph = authorized_graph(draft, row)
    inventory = { status: 'disabled' }
    if params[:inventory] == true
      authorize_inventory!
      inventory = Pabx::BrdInventory.new(Current.account).call
      authorize_inventory!
      graph = graph.authorized_copy
    end
    payload = base_payload.merge(revision: row.revision, plan: JrcContactCenter::BrdFlowPlan.new(graph).call, inventory: inventory)
    payload[:rehearsal] = rehearse_destination(graph, inventory) if params.key?(:dtmf)
    render json: payload
  end

  def simulate
    draft = draft_scope.find!(params[:id])
    source = params.require(:ivr_simulation)
    request = source.permit(:revision, :dtmf)
    row = selected_version(draft, request[:revision])
    result = simulate_version(draft, row, request[:dtmf], simulation_instant(source))
    render json: base_payload.merge(simulation: result, revision: row.revision)
  end

  private

  def local_restoration_input
    invalid = request.media_type != 'application/json' || request.raw_post.bytesize > 16_384
    raise JrcContactCenter::OperationError, 'invalid_ivr_local_restoration' if invalid

    body = JSON.parse(request.raw_post)
    valid = body.is_a?(Hash) && body.keys == ['local_restoration']
    raise JrcContactCenter::OperationError, 'invalid_ivr_local_restoration' unless valid

    body.fetch('local_restoration')
  rescue JSON::ParserError, Encoding::CompatibilityError
    raise JrcContactCenter::OperationError, 'invalid_ivr_local_restoration'
  end

  def simulation_instant(request)
    value = request[:at]
    return value unless value.is_a?(ActionController::Parameters)

    raise JrcContactCenter::OperationError, 'ivr_calendar_instant_required' unless value.keys.sort == %w[local timezone]

    value.permit(:local, :timezone).to_h
  end

  def history_page
    page = params.fetch(:page, '1')
    raise JrcContactCenter::OperationError, 'invalid_ivr_filter' unless page.is_a?(String) && page.match?(/\A[0-9]+\z/)

    page.to_i.clamp(1, 1_000_000)
  end

  def rehearse_destination(graph, inventory)
    now = Time.current
    ids = graph.nodes.values.filter_map { |node| node['queue_id'] }
    queues = draft_scope.access.queues.where(account_id: Current.account.id, unit_id: graph.unit_id, id: ids)
    JrcContactCenter::IvrQueueDispatch.new(graph: graph, account_id: Current.account.id, queues: queues, inventory: inventory, now: now)
                                     .call(digits: params[:dtmf], at: now.utc.iso8601)
  end

  def authorize_inventory!
    Current.account_user.reload
    access = JrcContactCenter::AccessScope.new(user_context: pundit_user)
    scope = JrcContactCenter::OrganizationalScope.new(account: Current.account, account_user: Current.account_user)
    active = Current.account.reload.active? && Current.user.reload.active_for_authentication?
    raise Pundit::NotAuthorizedError unless active && access.full_access? && access.policy.configure? && !scope.restricted?
  end

  def authorized_graph(draft, row)
    graph = JrcContactCenter::IvrGraph.new(row.definition, access: draft_scope.access, unit_id: draft.unit_id, origin_draft_id: draft.id)
    draft_scope.authorize_unchanged_scope!(draft, draft_scope.access.units.find(draft.unit_id))
    graph
  end

  def simulate_version(draft, row, input, at = nil)
    graph = authorized_graph(draft, row)
    JrcContactCenter::IvrSimulator.new(graph: graph).call(input: input, at: at)
  end

  def base_payload
    super.merge(timezone: Time.zone.tzinfo.identifier)
  end

  def authorize_drafts!
    response.headers['Cache-Control'] = 'no-store'
    authorize_contact_center!(:configure?)
  end

  def draft_scope
    @draft_scope ||= JrcContactCenter::IvrDraftAccess.new(context: pundit_user)
  end

  def selected_version(draft, revision = params[:revision])
    valid = revision.is_a?(Integer) && revision.positive?
    valid ||= revision.is_a?(String) && revision.match?(/\A[1-9][0-9]{0,9}\z/)
    raise ActiveRecord::RecordNotFound unless valid && revision.to_i <= 2_147_483_647

    draft.versions.where(account: Current.account).find_by!(revision: revision)
  end

  def write_draft(id: nil)
    request = params.require(:ivr_draft).permit(:unit_id, :name, :status, :request_id, :expected_revision, definition: {})
    raise JrcContactCenter::OperationError.new('ivr_revision_required', status: :precondition_required) unless request.key?(:expected_revision)

    input = JrcContactCenter::IvrDraftInput.new(**request.except(:unit_id).to_h.symbolize_keys)
    result = JrcContactCenter::IvrDraftWrite.new(context: pundit_user).call(input: input, id: id, unit_id: request[:unit_id])
    render json: base_payload.merge(item: present(result[:draft], result[:version]), replayed: result[:replayed],
                                    latest_revision: result[:latest_revision]), status: (id || result[:replayed] ? :ok : :created)
  end

  def present(draft, row, include_definition: true)
    JrcContactCenter::IvrDraftPresentation.version(draft, row, include_definition: include_definition)
  end
end
