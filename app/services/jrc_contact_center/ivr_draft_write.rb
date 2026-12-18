# frozen_string_literal: true

# Account authority lock precedes native unit and immutable draft locks.
class JrcContactCenter::IvrDraftWrite
  def initialize(context:)
    @context = context.slice(:account, :account_user, :user)
  end

  def call(input:, id: nil, unit_id: nil)
    JrcContactCenter::AuthorityTransaction.call(account: @context.fetch(:account), member: @context.fetch(:account_user)) do
      @scope = JrcContactCenter::IvrDraftAccess.new(context: @context)
      validate_creation_unit!(unit_id) unless id
      receipt = JrcContactCenter::IvrDraftVersion.find_by(account: @context.fetch(:account), request_id: input.request_id)
      next replay!(receipt, input, id, unit_id) if receipt

      draft = id ? @scope.relation.lock.find(id) : nil
      unit = @scope.access.units.lock('FOR NO KEY UPDATE').find(draft ? draft.unit_id : unit_id)
      @scope = JrcContactCenter::IvrDraftAccess.new(context: @context)
      @scope.access.units.find(unit.id)
      @scope.find!(draft.id) if draft
      write!(draft, unit, input)
    end
  end

  private

  def validate_creation_unit!(value)
    valid = value.is_a?(String) || value.is_a?(Integer)
    valid &&= value.to_s.match?(/\A[1-9][0-9]{0,18}\z/) && value.to_i.bit_length <= 63
    raise ActiveRecord::RecordNotFound unless valid
  end

  def write!(draft, unit, input)
    previous = draft&.latest_version
    conflict! unless input.expected_revision == (previous&.revision || 0)
    validate_definition!(draft, unit, input, previous)
    draft ||= JrcContactCenter::IvrDraft.create!(account: @context.fetch(:account), unit: unit, scope_snapshot: {}).reload
    actor = { actor_account_user_id: @context.fetch(:account_user).id, actor_user_id: @context.fetch(:user).id }
    attributes = input.attributes.merge(actor).merge(account: @context.fetch(:account), ivr_draft: draft, revision: input.expected_revision + 1)
    version = JrcContactCenter::IvrDraftVersion.create!(attributes).reload
    options = validation_audit_options
    JrcContactCenter::IvrDraftAudit.write!(draft, version, @scope.context, **options)
    { draft: draft, version: version, latest_revision: version.revision, replayed: false }
  end

  def validation_audit_options
    { audio_proofs: @audio_proofs, calendar_proofs: @calendar_proofs }.select { |_key, values| values.present? }
  end

  def validate_definition!(draft, unit, input, previous)
    @audio_proofs = []
    @calendar_proofs = []
    if input.status == 'archived'
      valid = previous && previous.name == input.name && previous.definition == input.definition
      raise JrcContactCenter::OperationError, 'ivr_archive_requires_unchanged_definition' unless valid
    else
      @scope.authorize_unchanged_scope!(draft, unit) if draft
      graph = JrcContactCenter::IvrGraph.new(input.definition, access: @scope.access, unit_id: unit.id, origin_draft_id: draft&.id)
      validate_catalog_selections!(graph, previous)
      @audio_proofs = graph.audio_proofs
      @calendar_proofs = graph.calendar_proofs
    end
  end

  def validate_catalog_selections!(graph, previous)
    nodes = previous&.status == 'draft' ? previous.definition.fetch('nodes').index_by { |node| node.fetch('id') } : {}
    selections = graph.nodes.values.filter_map do |node|
      next unless node['audio_reference']

      { reference: node.fetch('audio_reference'), previous: nodes[node.fetch('id')]&.fetch('audio_reference', nil) }
    end
    return if selections.empty?

    JrcContactCenter::AudioCatalogSelection.new(context: @context, unit_id: graph.unit_id).call(selections)
  end

  def replay!(version, input, id, unit_id)
    draft = @scope.find!(version.ivr_draft_id)
    own = version.actor_account_user_id == @context.fetch(:account_user).id && version.actor_user_id == @context.fetch(:user).id
    raise Pundit::NotAuthorizedError unless own

    same_target = id ? draft.id.to_s == id.to_s : version.revision == 1 && draft.unit_id.to_s == unit_id.to_s
    conflict! unless same_target && input.matches?(version)
    { draft: draft, version: version, latest_revision: draft.latest_version.revision, replayed: true }
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('stale_ivr_revision', status: :conflict)
  end
end
