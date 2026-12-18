require 'digest'

# Prepare the latest native local draft using its existing audit and Central
# origin. No parallel approval model, permission, command or provider success.
class JrcContactCenter::ConfigurationReview
  FIELDS = %w[expected_context impact_confirmed justification request_key].freeze
  UUID = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/
  TOKEN = /\A[0-9a-f]{64}\z/
  ERROR = 'invalid_configuration_review'.freeze

  def initialize(account:, member:, audit_id:)
    @account = account
    @member = account.account_users.find(member.id)
    @audit_id = JrcServiceDesk::Input.id(audit_id)
  end

  def preview
    with_source do |source, unit, context, selected, latest|
      require_latest!(selected, latest)
      context_payload(source, unit, context, latest)
    end
  end

  def create(input)
    values = validated_input(input)
    with_source do |source, unit, context, selected, latest|
      previous = repeated(values)
      if previous
        same_source = previous.auditable_type == source.class.name && previous.auditable_id == source.id
        stale! unless same_source
        current = latest.id == previous.id && current_review?(source, unit, context, previous)
        next replay(previous, values, current: current)
      end

      require_latest!(selected, latest)
      payload = context_payload(source, unit, context, latest)
      stale! unless ActiveSupport::SecurityUtils.secure_compare(payload.fetch('expected_context'), values.fetch('expected_context'))
      audit = record_review(source, latest, payload, values)
      { 'review_audit_id' => audit.id, 'replayed' => false, 'current' => true, 'provider_applied' => false }
    end
  end

  def self.require_for_request!(record, actor)
    JrcContactCenter::ConfigurationApprovalCatalog.with_review(record, actor) do |source, unit, context, audit|
      reviewer = new(account: source.account, member: context.fetch(:account_user), audit_id: audit.id)
      raise JrcApprovals::Error, 'CONFIGURATION_REVIEW_REQUIRED' unless reviewer.current_review?(source, unit, context, audit)
    end
  end

  def self.verify_evidence!(source, _context, audit)
    return unless audit.audited_changes.key?('configuration_review')

    metadata = audit.audited_changes.fetch('configuration_review')
    raise JrcApprovals::Error, 'EVIDENCE_UNVERIFIED' unless metadata.is_a?(Hash) && metadata['actor_member_id'].is_a?(Integer)

    member = source.account.account_users.find(metadata.fetch('actor_member_id'))
    JrcContactCenter::ConfigurationApprovalCatalog.with_review(source, member.user) do |current, unit, fresh, latest|
      review = new(account: source.account, member: member, audit_id: latest.id)
      valid = latest.id == audit.id && review.current_review?(current, unit, fresh, latest)
      raise JrcApprovals::Error, 'CONTEXT_STALE' unless valid
    end
  rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError
    raise JrcApprovals::Error, 'CONTEXT_STALE'
  end

  def current_review?(source, unit, context, audit)
    metadata = audit.audited_changes['configuration_review']
    return false unless review_actor?(audit, metadata)

    records = JrcContactCenter::ConfigurationAuditScope.new(context: context).call.where(auditable: source)
    base = records.find(metadata.fetch('base_audit_id'))
    return false unless base_matches?(base, audit, metadata)

    payload = context_payload(source, unit, context, base)
    current = payload.slice('source_revision', 'dependency_revision', 'impact') == metadata.slice('source_revision', 'dependency_revision', 'impact')
    values = { 'expected_context' => payload.fetch('expected_context'), 'impact_confirmed' => true,
               'justification' => metadata.fetch('justification'), 'request_key' => metadata.fetch('request_key') }
    current && metadata.fetch('input_digest') == JrcServiceDesk::CanonicalJson.digest(values)
  rescue ActiveRecord::RecordNotFound
    false
  end

  private

  def review_actor?(audit, metadata)
    audit.user_type == 'User' && audit.user_id == @member.user_id &&
      valid_metadata?(metadata) && metadata['actor_member_id'] == @member.id
  end

  def valid_metadata?(value)
    value.is_a?(Hash) && metadata_header?(value) && metadata_digests?(value) &&
      valid_key?(value['request_key']) && valid_reason?(value['justification'])
  end

  def metadata_header?(value)
    fields = %w[schema_version prepared_locally provider_applied base_audit_id base_audit_sha256 actor_member_id request_key
                input_digest justification source_revision dependency_revision impact]
    states = value['schema_version'].is_a?(Integer) && value.values_at('schema_version', 'prepared_locally', 'provider_applied') == [1, true, false]
    ids = %w[base_audit_id actor_member_id].all? { |key| value[key].is_a?(Integer) && value[key].positive? }
    value.keys.sort == fields.sort && states && ids
  end

  def metadata_digests?(value)
    %w[base_audit_sha256 input_digest source_revision dependency_revision].all? { |key| valid_token?(value[key]) }
  end

  def valid_key?(value)
    value.is_a?(String) && value.valid_encoding? && UUID.match?(value)
  end

  def valid_token?(value)
    value.is_a?(String) && value.valid_encoding? && TOKEN.match?(value)
  end

  def valid_reason?(value)
    value.is_a?(String) && value.valid_encoding? && value == value.strip && value.length.between?(1, 2000) && value.bytesize <= 8000
  end

  def base_matches?(base, review, metadata)
    JrcServiceDesk::CanonicalJson.digest(base.audited_changes) == metadata.fetch('base_audit_sha256') &&
      base.audited_changes.except('configuration_review') == review.audited_changes.except('configuration_review')
  end

  def with_source
    context = { account: @account, account_user: @member, user: @member.user }
    records = JrcContactCenter::ConfigurationAuditScope.new(context: context).call
    selected = records.where(auditable_type: JrcContactCenter::ConfigurationApprovalCatalog::MODELS.values.map(&:name)).find(@audit_id)
    model = JrcContactCenter::ConfigurationApprovalCatalog::MODELS.values.find { |value| value.name == selected.auditable_type }
    record = model.where(account_id: @account.id).find(selected.auditable_id)
    JrcContactCenter::ConfigurationApprovalCatalog.with_review(record, @member.user) do |source, unit, fresh, latest|
      yield source, unit, fresh, selected, latest
    end
  end

  def context_payload(source, unit, context, audit)
    dependencies = JrcContactCenter::ConfigurationReviewDependencies.new(source: source, unit: unit, context: context).call
    revision = JrcContactCenter::ConfigurationRevision.token(source)
    digest = JrcServiceDesk::CanonicalJson.digest(audit.audited_changes)
    model = source.class.name
    source_id = source.id
    audit_id = audit.id
    identity = [@account.id, @member.id, model, source_id, audit_id, digest, revision, dependencies]
    { 'expected_context' => JrcContactCenter::ConfigurationRevision.content_token(identity),
      'source_revision' => revision, 'dependency_revision' => dependencies.fetch('revision'),
      'audit_event_id' => audit_id, 'audit_sha256' => digest,
      'native_resource_type' => model, 'resource_id' => source_id,
      'source_name' => source.name, 'unit_id' => unit.id, 'unit_name' => unit.name,
      'comparison' => audit.audited_changes.fetch('attributes'),
      'impact' => dependencies.fetch('impact'), 'provider_applied' => false }
  end

  def validated_input(input)
    raise JrcContactCenter::OperationError, ERROR unless valid_input?(input)

    normalized = input.merge('justification' => input.fetch('justification').strip)
    raise JrcContactCenter::OperationError, ERROR unless valid_reason?(normalized.fetch('justification'))

    normalized
  end

  def valid_input?(input)
    return false unless input.is_a?(Hash) && input.keys.sort == FIELDS

    input['impact_confirmed'] == true && valid_key?(input['request_key']) && valid_token?(input['expected_context']) &&
      valid_input_reason?(input['justification'])
  end

  def valid_input_reason?(value)
    value.is_a?(String) && value.valid_encoding? && value.bytesize <= 8000
  end

  def repeated(values)
    Audited.audit_class.where(associated: @account, user_type: 'User', user_id: @member.user_id,
                              comment: JrcContactCenter::ConfigurationAudit::COMMENT)
           .where("audited_changes -> 'configuration_review' ->> 'request_key' = ?", values.fetch('request_key'))
           .where("audited_changes -> 'configuration_review' ->> 'actor_member_id' = ?", @member.id.to_s).order(:id).last
  end

  def replay(previous, values, current:)
    review = previous.audited_changes.fetch('configuration_review')
    stale! unless review.fetch('input_digest') == JrcServiceDesk::CanonicalJson.digest(values)

    { 'review_audit_id' => previous.id, 'replayed' => true, 'current' => current, 'provider_applied' => false }
  end

  def record_review(source, audit, payload, values)
    metadata = { 'schema_version' => 1, 'prepared_locally' => true, 'provider_applied' => false,
                 'base_audit_id' => audit.id, 'base_audit_sha256' => JrcServiceDesk::CanonicalJson.digest(audit.audited_changes),
                 'actor_member_id' => @member.id, 'request_key' => values.fetch('request_key'),
                 'input_digest' => JrcServiceDesk::CanonicalJson.digest(values), 'justification' => values.fetch('justification') }
    metadata.merge!(payload.slice('source_revision', 'dependency_revision', 'impact'))
    Audited.audit_class.create!(
      auditable: source, associated: @account, user: @member.user, action: 'update',
      comment: JrcContactCenter::ConfigurationAudit::COMMENT,
      audited_changes: audit.audited_changes.deep_dup.merge('configuration_review' => metadata)
    )
  end

  def require_latest!(selected, latest)
    stale! unless selected.id == latest.id
  end

  def stale!
    raise JrcContactCenter::OperationError.new('configuration_review_stale', status: :conflict)
  end
end
