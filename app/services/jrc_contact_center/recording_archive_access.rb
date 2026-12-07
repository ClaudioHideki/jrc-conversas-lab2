# frozen_string_literal: true

# Both native recording scopes remain authoritative for every selected file.
class JrcContactCenter::RecordingArchiveAccess
  SOURCE_FIELDS = %w[external_unique_id recording_reference synced_at provider external_tenant extension].freeze

  attr_reader :account

  def initialize(context:)
    @context = context
    @account = context.fetch(:account)
    @member = context.fetch(:account_user)
    @actor = context.fetch(:user)
  end

  def capture(items)
    authorized do |reader|
      items.map { |item| snapshot(reader, item) }
    end
  end

  def bytes(entry)
    # Provider I/O and compression must never hold the account authorization lock.
    Pabx::Provider.new(entry.fetch(:integration)).recording(entry.fetch(:record))
  end

  def finalize!(entries, operation_id)
    authorized do |reader|
      current = entries.map do |entry|
        value = snapshot(reader, entry.fetch(:selection))
        unless value.fetch(:identity) == entry.fetch(:identity)
          raise JrcContactCenter::OperationError.new('recording_archive_source_changed', status: :conflict)
        end
        value
      end
      current.each { |entry| audit!(entry, operation_id) }
    end
  end

  private

  def authorized
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      @actor.reload
      raise Pundit::NotAuthorizedError unless @actor.active_for_authentication?
      raise Pundit::NotAuthorizedError unless @member.account_id == @account.id && @member.user_id == @actor.id

      yield JrcContactCenter::RecordedCalls.new(account: @account, member: @member)
    end
  end

  def snapshot(reader, item)
    record, call = reader.find(item.fetch('recording_id'), action: :download)
    unless call.id.to_s == item.fetch('call_session_id')
      raise JrcContactCenter::OperationError.new('recording_link_changed', status: :conflict)
    end
    integration = @account.telephony_integration
    identity = [record.attributes.slice(*SOURCE_FIELDS), call.id, call.current_unit_id, call.current_queue_id,
                integration.id, Pabx::Settings.new(integration).fingerprint]
    { selection: item, record: record, call: call, integration: integration, identity: identity }
  end

  def audit!(entry, operation_id)
    call = entry.fetch(:call)
    changes = { 'schema_version' => 1, 'operation' => 'download', 'archive_operation_id' => operation_id,
                'call_session_id' => call.id.to_s, 'unit_id' => call.current_unit_id&.to_s, 'queue_id' => call.current_queue_id&.to_s }
    Audited.audit_class.create!(auditable: entry.fetch(:record), associated: @account, user: @actor, action: 'read',
                               comment: 'jrc_contact_center_recording_access_v1',
                               audited_changes: changes.merge(JrcContactCenter::RecordingAudit.scope_fields(call)))
  end
end
