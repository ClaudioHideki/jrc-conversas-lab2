# frozen_string_literal: true

# Prepare another local immutable IVR revision from an authorized complete
# native version. This never reverses or publishes the applied PBX state.
class JrcContactCenter::IvrLocalRestoration
  FIELDS = %w[expected_revision justification request_id source_revision source_sha256].freeze
  ERROR = 'invalid_ivr_local_restoration'

  def initialize(context:)
    @context = context.slice(:account, :account_user, :user)
  end

  def call(id:, input:)
    values = validated_input(input)
    JrcContactCenter::AuthorityTransaction.call(account: @context.fetch(:account), member: @context.fetch(:account_user)) do
      scope = JrcContactCenter::IvrDraftAccess.new(context: @context)
      draft = scope.relation.lock.find(JrcServiceDesk::Input.id(id))
      restore!(scope, draft, values)
    end
  end

  private

  def restore!(scope, draft, values)
    source = draft.versions.where(account: @context.fetch(:account)).find_by!(revision: values.fetch('source_revision'))
    conflict! unless source.integrity_sha256 == values.fetch('source_sha256')
    previous = draft.latest_version
    native = native_input(source, values)
    result = JrcContactCenter::IvrDraftWrite.new(context: scope.context).call(input: native, id: draft.id)
    receipt = receipt_for(source, values)
    result[:replayed] ? verify_replay!(result[:version], receipt) : record!(draft, previous, result[:version], scope.context, receipt)
    result.merge(local_restoration: receipt)
  end

  def validated_input(value)
    valid = value.is_a?(Hash) && value.keys.sort == FIELDS
    valid &&= valid_values?(value)
    raise JrcContactCenter::OperationError, ERROR unless valid

    value.merge('justification' => value.fetch('justification').strip, 'request_id' => value.fetch('request_id').downcase)
  end

  def valid_values?(value)
    valid_revisions?(value) && valid_reason?(value['justification']) && valid_sha?(value['source_sha256']) &&
      value['request_id'].is_a?(String) && value['request_id'].valid_encoding?
  end

  def valid_revisions?(value)
    current = value['expected_revision']
    source = value['source_revision']
    current.is_a?(Integer) && source.is_a?(Integer) && source.positive? && source < current && current < 2_147_483_647
  end

  def valid_reason?(value)
    value.is_a?(String) && value.valid_encoding? && value.strip.length.between?(1, 2000) && value.bytesize <= 8000
  end

  def valid_sha?(value)
    value.is_a?(String) && value.valid_encoding? && value.match?(/\A[0-9a-f]{64}\z/)
  end

  def native_input(source, values)
    JrcContactCenter::IvrDraftInput.new(
      name: source.name, status: 'draft', definition: source.definition,
      request_id: values.fetch('request_id'), expected_revision: values.fetch('expected_revision')
    )
  end

  def receipt_for(source, values)
    { 'schema_version' => 1, 'local_only' => true, 'provider_applied' => false,
      'source_version_id' => source.id.to_s, 'source_revision' => source.revision, 'source_sha256' => source.integrity_sha256,
      'base_revision' => values.fetch('expected_revision'), 'justification' => values.fetch('justification'),
      'request_id' => values.fetch('request_id') }
  end

  def restoration_audits(version)
    Audited.audit_class.where(
      associated: @context.fetch(:account), auditable: version, user: @context.fetch(:user),
      action: 'copy', comment: JrcContactCenter::ConfigurationAudit::COMMENT
    ).where("audited_changes ? 'ivr_local_restoration'")
  end

  def verify_replay!(version, receipt)
    audit = restoration_audits(version).sole
    conflict! unless audit.audited_changes.fetch('ivr_local_restoration') == receipt
  rescue ActiveRecord::RecordNotFound, ActiveRecord::SoleRecordExceeded
    conflict!
  end

  def record!(draft, previous, version, context, receipt)
    attributes = %w[revision status integrity_sha256]
    Audited.audit_class.create!(
      auditable: version, associated: context.fetch(:account), user: context.fetch(:user),
      action: 'copy', comment: JrcContactCenter::ConfigurationAudit::COMMENT, audited_changes: {
        'schema_version' => 1, 'attributes' => [previous.slice(*attributes), version.slice(*attributes)],
        'cc_scope' => { 'before' => draft.scope_snapshot, 'after' => draft.scope_snapshot },
        'omitted_fields' => %w[name definition], 'ivr_local_restoration' => receipt
      }
    )
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('stale_ivr_local_restoration', status: :conflict)
  end
end
