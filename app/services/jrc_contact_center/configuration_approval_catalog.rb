# frozen_string_literal: true

# Read-only origin contracts for the existing Central de Aprovacoes. Registration
# creates no policy, grant, provider command or assertion of PABX application.
class JrcContactCenter::ConfigurationApprovalCatalog
  MODELS = { 'contact_center.unit_configuration' => JrcContactCenter::Unit,
             'contact_center.queue_configuration' => JrcContactCenter::Queue }.freeze
  FIELDS = { 'resource_kind' => 'string', 'unit_id' => 'integer', 'configuration_revision' => 'string',
             'audit_event_id' => 'integer', 'audit_sha256' => 'string', 'provider_applied' => 'boolean' }.freeze

  class << self
    def keys
      MODELS.keys
    end

    def include?(key)
      MODELS.key?(key)
    end

    def install!
      MODELS.each do |key, model|
        entries = JrcApprovals::Catalog.instance_variable_get(:@entries)
        next if entries[key]&.model.equal?(model)
        raise JrcApprovals::Error, 'DUPLICATE_CATALOG' if entries[key] && entries[key].model&.name != model.name

        JrcApprovals::Catalog.instance_variable_get(:@mutex).synchronize { entries.delete(key) }
        register!(key, model)
      end
    end

    def permitted?(record, actor, permission)
      with_source(record, actor, permission: permission) { true }
    rescue ActiveRecord::RecordNotFound, Pundit::NotAuthorizedError, JrcContactCenter::OperationError
      false
    end

    def capture(record, actor)
      with_source(record, actor, permission: :view) do |source, unit, context|
        audit = current_audit!(source, context)
        links = organizational_scope!(unit, context)
        values = { 'resource_kind' => source.class.name, 'unit_id' => unit.id,
                   'configuration_revision' => JrcContactCenter::ConfigurationRevision.token(source),
                   'audit_event_id' => audit.id,
                   'audit_sha256' => JrcServiceDesk::CanonicalJson.digest(audit.audited_changes),
                   'provider_applied' => false }
        links.merge('values' => values)
      end
    end

    def verify(record, actor)
      with_source(record, actor, permission: :approve) do |source, unit, context|
        audit = current_audit!(source, context)
        JrcContactCenter::ConfigurationReview.verify_evidence!(source, context, audit)
        organizational_scope!(unit, context)
        true
      end
    end

    def with_review(record, actor)
      with_source(record, actor, permission: :configure) do |source, unit, context|
        yield source, unit, context, current_audit!(source, context)
      end
    end

    private

    def register!(key, model)
      JrcApprovals::Catalog.register(
        key: key, version: 1, model: model, fields: FIELDS,
        authorize: ->(actor, row) { permitted?(row, actor, :view) },
        request_authorize: ->(actor, row) { permitted?(row, actor, :configure) },
        capture: ->(row, actor) { capture(row, actor) },
        verify: ->(row, actor) { verify(row, actor) }
      )
    end

    def with_source(record, actor, permission:)
      raise ActiveRecord::RecordNotFound unless MODELS.values.include?(record.class)

      account = record.account
      member = account.account_users.find_by!(user_id: actor&.id)
      JrcContactCenter::AuthorityTransaction.call(account: account, member: member) do
        context = { account: account, user: member.user.reload, account_user: member }
        access = authorized_access!(context, permission)

        relation = record.is_a?(JrcContactCenter::Unit) ? access.units : access.queues
        source = relation.find(record.id)
        unit = source.is_a?(JrcContactCenter::Unit) ? source : access.units.find(source.unit_id)
        yield source, unit, context
      end
    end

    def authorized_access!(context, permission)
      access = JrcContactCenter::AccessScope.new(user_context: context)
      allowed = context.fetch(:user).active_for_authentication? && access.policy.audit?
      action = permission == :view ? :access : permission
      raise Pundit::NotAuthorizedError unless allowed && access.policy.public_send("#{action}?")

      access
    end

    def current_audit!(source, context)
      records = Audited.audit_class.where(associated_type: 'Account', associated_id: source.account_id,
                                          auditable_type: source.class.name, auditable_id: source.id,
                                          comment: JrcContactCenter::ConfigurationAudit::COMMENT, action: %w[create update])
      latest = records.order(id: :desc).first!
      visible = JrcContactCenter::ConfigurationAuditScope.new(context: context, relation: records).call.find(latest.id)
      actual = JrcServiceDesk::CanonicalJson.normalize(JrcContactCenter::ConfigurationAuditSnapshot.capture(source).fetch('attributes'))
      recorded = JrcServiceDesk::CanonicalJson.normalize(visible.audited_changes.dig('attributes', 1))
      raise JrcApprovals::Error, 'EVIDENCE_UNVERIFIED' unless actual == recorded

      visible
    end

    def organizational_scope!(unit, context)
      links = unit.settings.slice('issuer_company_id', 'business_unit_id')
      raise JrcApprovals::Error, 'EXPLICIT_APPROVAL_SCOPE_REQUIRED' if links['issuer_company_id'].blank?

      JrcContactCenter::OrganizationalScope.new(account: unit.account, account_user: context.fetch(:account_user)).authorize_links!(links)
      company = JrcServiceDesk::Input.id(links.fetch('issuer_company_id'))
      business = links['business_unit_id'].present? ? JrcServiceDesk::Input.id(links.fetch('business_unit_id')) : nil
      JrcApprovals::Authorization.scope!(unit.account, company, business)
      { 'issuer_company_id' => company, 'business_unit_id' => business }
    end
  end
end
