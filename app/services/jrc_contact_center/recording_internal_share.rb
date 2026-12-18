# frozen_string_literal: true

# An audited navigation link. It grants no access and never requests provider bytes.
class JrcContactCenter::RecordingInternalShare
  COMMENT = 'jrc_contact_center_recording_internal_share_v1'
  UUID = /\A[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i

  def initialize(account:, member:)
    @account = account
    @member = member
  end

  def call(recording_id:, call_session_id:, request_id:)
    @recording_id = identifier!(recording_id)
    @call_id = identifier!(call_session_id)
    raise JrcContactCenter::OperationError, 'invalid_recording_share' unless request_id.is_a?(String) && UUID.match?(request_id)

    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      @member.user.reload
      reader = JrcContactCenter::RecordedCalls.new(account: @account, member: @member)
      record, call = reader.find(@recording_id, action: :share)
      raise JrcContactCenter::OperationError.new('recording_link_changed', status: :conflict) unless call.id.to_s == @call_id

      audit = audit!(record, call, request_id)
      { recording_id: record.id.to_s, call_session_id: call.id.to_s, request_id: request_id,
        audit_id: audit.id.to_s, path: application_path }
    end
  end

  private

  def identifier!(value)
    valid = value.is_a?(String) && value.valid_encoding? && value.match?(/\A[1-9][0-9]{0,18}\z/)
    raise JrcContactCenter::OperationError, 'invalid_recording_share' unless valid && value.to_i <= 9_223_372_036_854_775_807

    value
  end

  def application_path
    "/app/accounts/#{@account.id}/contact-center/gravacoes?recording_id=#{@recording_id}&call_session_id=#{@call_id}"
  end

  def audit!(record, call, request_id)
    identity = { associated: @account, user: @member.user, comment: COMMENT, request_uuid: request_id }
    existing = Audited.audit_class.find_by(identity)
    return existing_audit!(existing, record, call) if existing

    fields = { 'schema_version' => 1, 'operation' => 'share', 'call_session_id' => call.id.to_s,
               'unit_id' => call.current_unit_id&.to_s, 'queue_id' => call.current_queue_id&.to_s }
    Audited.audit_class.create!(identity.merge(auditable: record, action: 'read',
                                               audited_changes: fields.merge(JrcContactCenter::RecordingAudit.scope_fields(call))))
  end

  def existing_audit!(audit, record, call)
    valid = audit.auditable_type == record.class.base_class.name && audit.auditable_id == record.id && audit.action == 'read'
    valid &&= audit.audited_changes['operation'] == 'share' && audit.audited_changes['call_session_id'] == call.id.to_s
    raise JrcContactCenter::OperationError.new('recording_share_conflict', status: :conflict) unless valid

    audit
  end
end
