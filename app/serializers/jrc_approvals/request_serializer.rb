class JrcApprovals::RequestSerializer
  def initialize(record)
    @record = record
  end

  def as_json(*)
    @record.attributes.slice('id', 'state', 'lock_version', 'cycle', 'policy_version_id', 'resource_type', 'resource_id',
                             'module_key', 'event_key', 'expires_at', 'fingerprint').merge(
                               'issuer_company_id' => @record.issuer_company_id, 'business_unit_id' => @record.business_unit_id,
                               'created_at' => @record.created_at, 'updated_at' => @record.updated_at,
                               'requester_id' => @record.requester_id, 'requester_name' => @record.requester.user.name,
                               'policy_name' => @record.policy_version.publication['name'], 'policy_version' => @record.policy_version.version,
                               'stages' => stages
                             ).merge(origin)
  end

  private

  def origin
    return pause_origin if pause_origin?
    return configuration_origin if configuration_origin?

    if @record.resource_type == 'JrcRelationship::BatchReview' &&
       @record.module_key == 'relationship' && @record.event_key == 'portfolio_distribution'
      return { 'origin' => { kind: 'portfolio_distribution', review_id: @record.resource_id } }
    end

    return {} unless authority_origin?

    proposal = JrcBackoffice::AuthorityProposal.where(account_id: @record.account_id).find(@record.resource_id)
    { 'origin' => { kind: 'contract_authority', backoffice_request_id: proposal.backoffice_request_id,
                    contract_version_id: proposal.contract_version_id } }
  end

  def authority_origin?
    @record.resource_type == 'JrcBackoffice::AuthorityProposal' && @record.module_key == 'contracts' &&
      @record.event_key == 'signer_authority'
  end

  def configuration_origin?
    return false unless @record.module_key == 'contact_center'

    key = "#{@record.module_key}.#{@record.event_key}"
    model = JrcContactCenter::ConfigurationApprovalCatalog::MODELS[key]
    model && @record.resource_type == model.name
  end

  # The authorized immutable request contains identifiers/digests, not raw audit changes.
  def configuration_origin
    values = @record.snapshot.fetch('values').slice('configuration_revision', 'audit_event_id', 'audit_sha256')
    { 'origin' => values.merge('kind' => 'contact_center_configuration', 'local_only' => true, 'provider_confirmed' => false) }
  end

  def pause_origin?
    @record.resource_type == 'JrcContactCenter::PauseApprovalScope' &&
      @record.module_key == 'contact_center' && @record.event_key == 'pause'
  end

  # Only the already-authorized immutable request snapshot, never a live whole-account pause payload.
  def pause_origin
    values = @record.snapshot.fetch('values').slice('context_digest', 'reason_code', 'reason_label', 'scope_unit_ids',
                                                    'scope_unit_names', 'unit_count', 'justification_digest')
    { 'origin' => values.merge('kind' => 'contact_center_pause', 'scope_id' => @record.resource_id.to_s,
                               'historical' => true, 'own_scope_only' => true, 'local_only' => true, 'provider_confirmed' => false) }
  end

  def stages
    @record.stage_plan.map do |step|
      approved = @record.decisions.count do |vote|
        vote.cycle == @record.cycle && vote.step_code == step['code'] && vote.decision == 'approved'
      end
      { 'code' => step['code'], 'quorum' => step['quorum'], 'approved_count' => approved }
    end
  end
end
