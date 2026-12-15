# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcContactCenter::ConfigurationApprovalCatalog, :approval_core do
  let(:scope) { approval_scope }
  let(:account) { scope.fetch(:account) }
  let(:rights) do
    JrcApprovals::Authorization::PERMISSIONS +
      %w[jrc_contact_center_view jrc_contact_center_configure jrc_contact_center_audit jrc_contact_center_approve]
  end
  let(:author) { approval_actor(scope, permissions: rights) }
  let(:approver) { approval_actor(scope, permissions: rights) }
  let(:unit) do
    JrcContactCenter::Unit.create!(account: account, code: 'SYNTHETIC', name: 'SYNTHETIC local configuration', kind: 'sac',
                                   settings: { issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id })
  end
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SYNTHETIC', name: 'SYNTHETIC queue') }
  let(:manager) { JrcApprovals::Policies.new(account: account, user: author.user) }

  before do
    account.enable_features!('jrc_contact_center', 'custom_roles', 'audit_logs')
    [author, approver].each { |member| JrcContactCenter::AccessGrant.create!(account: account, account_user: member, eligible: true) }
  end

  native_authority_withdrawals = %w[approval visibility].freeze
  native_decision_types = %w[approved rejected returned escalated].freeze
  %w[unit queue].each do |kind|
    context "with the native #{kind} origin" do
      let(:source) { public_send(kind) }
      let(:key) { "contact_center.#{kind}_configuration" }
      let(:snapshot) { JrcApprovals::Catalog.snapshot(account: account, user: author.user, key: key, resource_id: source.id) }
      let(:policy) do
        record = manager.create!(code: "synthetic-#{kind}", name: 'SYNTHETIC current source review', module_key: 'contact_center',
                                 event_key: "#{kind}_configuration", issuer_company_id: scope[:company].id,
                                 business_unit_id: scope[:unit].id, definition: approval_definition([approver]))
        manager.validate!(policy_id: record.id, expected_version: record.lock_version)
        manager.publish!(policy_id: record.id, expected_version: record.reload.lock_version)
        record
      end
      let(:request_service) { JrcApprovals::Requests.new(account: account, user: author.user) }
      def source_review
        record = Audited.audit_class.where(associated: account, auditable: source,
                                           comment: JrcContactCenter::ConfigurationAudit::COMMENT).order(:id).last!
        service = JrcContactCenter::ConfigurationReview.new(account: account, member: author, audit_id: record.id)
        preview = service.preview
        service.create('expected_context' => preview.fetch('expected_context'), 'impact_confirmed' => true,
                       'justification' => 'SYNTHETIC explicit local review', 'request_key' => SecureRandom.uuid)
      end
      let(:pending) do
        policy
        source_review
        request_service.create!(key: key, resource_id: source.id, idempotency_key: 'synthetic-review').sole
      end

      it 'preserves an already persisted legacy request without a review backfill or a changed snapshot' do
        policy
        legacy = snapshot
        version = JrcApprovals::PolicyVersion.where(policy_id: policy.id, account_id: account.id).order(:id).last!
        plan = JrcApprovals::ApprovalPlan.new(account: account).call(version: version, snapshot: legacy, requester_id: author.id)
        # Persist the historical request shape directly as fixture data. Runtime
        # API creation still enforces the new preparation gate in its own tests.
        record = JrcApprovals::Request.create!(
          account: account, policy_version: version, requester: author,
          issuer_company_id: legacy.fetch('issuer_company_id'), business_unit_id: legacy.fetch('business_unit_id'),
          resource_type: legacy.fetch('resource_type'), resource_id: legacy.fetch('resource_id'),
          module_key: 'contact_center', event_key: "#{kind}_configuration", request_key: 'synthetic-historical-local-review',
          snapshot: legacy, stage_plan: plan,
          input_digest: JrcApprovals::Ledger.digest('snapshot' => legacy, 'requester_id' => author.id),
          fingerprint: JrcApprovals::Ledger.digest('snapshot' => legacy, 'requester_id' => author.id,
                                                   'policy_digest' => version.digest, 'policy_version_id' => version.id, 'stage_plan' => plan),
          expires_at: Time.current + version.definition.fetch('expires_in_seconds').seconds
        )
        JrcApprovals::Ledger.audit!(account: account, actor: author, event: 'request_created', key: "request:#{record.id}:created",
                                    data: { fingerprint: record.fingerprint, state: record.state },
                                    request_id: record.id, policy_version_id: version.id)
        original_audit = Audited.audit_class.find(legacy.fetch('values').fetch('audit_event_id'))
        expect(original_audit.audited_changes).not_to have_key('configuration_review')
        expect(request_service.create!(key: key, resource_id: source.id,
                                       idempotency_key: 'synthetic-historical-local-review').sole.id).to eq(record.id)
        approval_vote(scope, approver, record)
        expect(record.reload.state).to eq('approved')
        expect(record.snapshot).to eq(legacy)
        expect(original_audit.reload.audited_changes).not_to have_key('configuration_review')
        expect(JrcContactCenter::Command.where(account: account)).to be_empty
      end

      it 'captures only the exact persisted revision and an authorized physical audit reference' do
        values = snapshot.fetch('values')
        audit = Audited.audit_class.find(values.fetch('audit_event_id'))
        expect(values).to include('unit_id' => unit.id, 'provider_applied' => false,
                                  'configuration_revision' => JrcContactCenter::ConfigurationRevision.token(source))
        expect(values.fetch('audit_sha256')).to eq(JrcServiceDesk::CanonicalJson.digest(audit.audited_changes))
        expect(audit.auditable).to eq(source)
        expect(snapshot).to include('issuer_company_id' => scope[:company].id, 'business_unit_id' => scope[:unit].id)
      end

      it 'creates no policy, request, command or grant when reading the source' do
        source
        before = [JrcApprovals::Policy.count, JrcApprovals::Request.count, JrcContactCenter::Command.count, JrcContactCenter::AccessGrant.count]
        snapshot
        expect([JrcApprovals::Policy.count, JrcApprovals::Request.count, JrcContactCenter::Command.count,
                JrcContactCenter::AccessGrant.count]).to eq(before)
      end

      it 'uses the selected native policy and never equates approval with provider application' do
        record = pending
        vote = approval_vote(scope, approver, record)
        expect(record.reload.state).to eq('approved')
        expect(vote.actor_id).to eq(approver.id)
        expect(record.snapshot.fetch('values').fetch('provider_applied')).to be(false)
        expect(JrcContactCenter::Command.where(account: account)).to be_empty
      end

      it 'refuses a changed local dependency after preparation without rewriting the captured request' do
        record = pending
        original = record.snapshot.deep_dup
        JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: approver,
                                                  role: 'agent', priority: 1, active: true)
        expect { approval_vote(scope, approver, record) }.to raise_error(JrcApprovals::Error, 'CONTEXT_STALE')
        expect(record.reload.snapshot).to eq(original)
        expect(record.decisions).to be_empty
      end

      it 'requires a new review after the original author loses native configuration authority' do
        record = pending
        author.custom_role.update!(permissions: rights - ['jrc_contact_center_configure'])
        expect { approval_vote(scope, approver, record) }.to raise_error(JrcApprovals::Error, 'CONTEXT_STALE')
        expect(record.reload.decisions).to be_empty
      end

      it 'serializes only sealed source identifiers without leaking raw configuration audit changes' do
        origin = JrcApprovals::RequestSerializer.new(pending).as_json.fetch('origin')
        expect(origin).to include('kind' => 'contact_center_configuration', 'local_only' => true, 'provider_confirmed' => false)
        expect(origin.slice('audit_event_id', 'audit_sha256', 'configuration_revision')).to eq(pending.snapshot.fetch('values')
          .slice('audit_event_id', 'audit_sha256', 'configuration_revision'))
        expect(origin.keys).not_to include('before', 'after', 'settings', 'audited_changes')
      end

      it 'requires a policy instead of allowing an absent rule' do
        source_review
        expect { request_service.create!(key: key, resource_id: source.id, idempotency_key: 'no-policy') }
          .to raise_error(JrcApprovals::Error, 'POLICY_REQUIRED')
        expect(JrcApprovals::Request.where(account: account)).to be_empty
      end

      it 'blocks a configuration edit after request capture without rewriting history' do
        record = pending
        original = record.snapshot.deep_dup
        source.update!(name: 'SYNTHETIC revised locally')
        expect { approval_vote(scope, approver, record) }.to raise_error(JrcApprovals::Error, 'CONTEXT_STALE')
        expect(record.reload.snapshot).to eq(original)
        expect(record.decisions).to be_empty
        request_service.transition!(request_id: record.id, action: 'invalidate', expected_version: record.lock_version,
                                    reason: 'SYNTHETIC source changed')
        expect(record.reload.state).to eq('stale')
      end

      it 'does not borrow an earlier audit after an unaudited native row mutation' do
        source
        source.class.connection.execute(source.class.sanitize_sql_array(
                                          ["UPDATE #{source.class.quoted_table_name} SET name = ? WHERE id = ?", 'SYNTHETIC unaudited change',
                                           source.id]
                                        ))
        expect { snapshot }.to raise_error(JrcApprovals::Error, 'EVIDENCE_UNVERIFIED')
      end

      it 'rechecks the explicit Call Center approval permission on every decision and replay' do
        record = pending
        approver.custom_role.update!(permissions: rights - ['jrc_contact_center_approve'])
        expect { approval_vote(scope, approver, record) }.to raise_error(Pundit::NotAuthorizedError)
        expect(record.reload.decisions).to be_empty
      end

      it 'does not offer a native approval action after the approver loses its source authority' do
        record = pending
        approver.custom_role.update!(permissions: rights - ['jrc_contact_center_approve'])
        choices = JrcApprovals::DecisionOptions.call(account: account, user: approver.user, record: record)
        expect(choices).to eq([])
        expect(record.reload.decisions).to be_empty
      end

      it 'excludes a Central-only approver instead of manufacturing the missing native right' do
        approver.custom_role.update!(permissions: rights - ['jrc_contact_center_approve'])
        expect { policy }.to raise_error(JrcApprovals::Error, 'INSUFFICIENT_APPROVERS')
        expect(approver.custom_role.reload.permissions).not_to include('jrc_contact_center_approve')
      end

      native_authority_withdrawals.each do |withdrawal|
        it "rejects delegated authority after its principal loses native #{withdrawal}" do
          delegate = approval_actor(scope, permissions: rights)
          JrcContactCenter::AccessGrant.create!(account: account, account_user: delegate, eligible: true)
          approver.custom_role.update!(permissions: rights - ['jrc_contact_center_configure'])
          membership = JrcContactCenter::QueueMembership.create!(account: account, queue: queue, account_user: approver,
                                                                 role: 'agent', priority: 1, active: true)
          definition = approval_definition([approver]).merge('delegation_allowed' => true)
          candidate = manager.create!(code: 'synthetic-delegated-source', name: 'SYNTHETIC delegated source review',
                                      module_key: 'contact_center', event_key: "#{kind}_configuration",
                                      issuer_company_id: scope[:company].id, business_unit_id: scope[:unit].id, definition: definition)
          manager.validate!(policy_id: candidate.id, expected_version: candidate.lock_version)
          manager.publish!(policy_id: candidate.id, expected_version: candidate.reload.lock_version)
          source_review
          record = request_service.create!(key: key, resource_id: source.id, idempotency_key: 'synthetic-delegated-review').sole
          grant = JrcApprovals::Delegations.new(account: account, user: author.user).create!(
            policy_version_id: record.policy_version_id, step_code: 'review', principal_id: approver.id, delegate_id: delegate.id,
            actions: JrcApprovals::Definition::ACTIONS, reason: 'SYNTHETIC explicit temporary cover',
            starts_at: 1.minute.ago, ends_at: 1.hour.from_now
          )
          expect(JrcApprovals::DecisionOptions.call(account: account, user: delegate.user, record: record)).not_to be_empty
          delegate.custom_role.update!(permissions: rights - ['jrc_contact_center_approve'])
          expect(JrcApprovals::DecisionOptions.call(account: account, user: delegate.user, record: record)).to eq([])
          JrcApprovals::Definition::ACTIONS.each do |decision|
            expect { approval_vote(scope, delegate, record, delegation_id: grant.id, decision: decision) }
              .to raise_error(Pundit::NotAuthorizedError)
          end
          delegate.custom_role.update!(permissions: rights)
          if withdrawal == 'approval'
            approver.custom_role.update!(permissions: rights - %w[jrc_contact_center_configure jrc_contact_center_approve])
          else
            membership.update!(active: false)
          end
          expect(JrcApprovals::DecisionOptions.call(account: account, user: delegate.user, record: record)).to eq([])
          # With a prepared review, withdrawing a configured membership changes
          # the sealed dependency fingerprint before native voter eligibility.
          # Reject the exact stale-context error; never accept a generic failure.
          if withdrawal == 'visibility'
            expect { approval_vote(scope, delegate, record, delegation_id: grant.id) }
              .to raise_error(JrcApprovals::Error, 'CONTEXT_STALE')
          else
            expect { approval_vote(scope, delegate, record, delegation_id: grant.id) }.to raise_error(Pundit::NotAuthorizedError)
          end
          expect(record.reload.decisions).to be_empty
          expect(record.state).to eq('pending')
        end
      end

      native_decision_types.each do |decision|
        it "rejects #{decision} after native authority is withdrawn, preserving pending state" do
          record = pending
          approver.custom_role.update!(permissions: rights - ['jrc_contact_center_approve'])
          expect { approval_vote(scope, approver, record, decision: decision) }.to raise_error(Pundit::NotAuthorizedError)
          expect(record.reload.decisions).to be_empty
          expect(record.state).to eq('pending')
        end
      end

      it 'does not replace configuration authority with Central request authority' do
        policy
        author.custom_role.update!(permissions: rights - ['jrc_contact_center_configure'])
        expect { request_service.create!(key: key, resource_id: source.id, idempotency_key: 'forbidden-source') }
          .to raise_error(Pundit::NotAuthorizedError)
      end

      it 'withdraws access after explicit eligibility is revoked' do
        source
        JrcContactCenter::AccessGrant.find_by!(account: account, account_user: author).update!(eligible: false)
        expect { snapshot }.to raise_error(Pundit::NotAuthorizedError)
      end

      it 'requires current audit access in addition to ordinary configuration rights' do
        source
        author.custom_role.update!(permissions: rights - ['jrc_contact_center_audit'])
        expect { snapshot }.to raise_error(Pundit::NotAuthorizedError)
      end

      it 'refuses a caller account other than the persisted source account' do
        foreign = create(:account)
        foreign.enable_features!('jrc_approvals', 'jrc_contact_center')
        expect { JrcApprovals::Catalog.snapshot(account: foreign, user: author.user, key: key, resource_id: source.id) }
          .to raise_error(ActiveRecord::RecordNotFound)
      end

      it 'withdraws the old organizational scope after a coverage revocation' do
        source
        JrcCrm::UserBusinessUnit.where(account: account, user: author.user).find_each { |grant| grant.update!(active: false) }
        expect { snapshot }.to raise_error(Pundit::NotAuthorizedError)
      end

      it 'requires the current account feature and does not use an administrative fallback' do
        source
        account.disable_features!('jrc_contact_center')
        expect { snapshot }.to raise_error(Pundit::NotAuthorizedError)
      end

      it 'replays identical requests without duplicating snapshots or approval audit events' do
        first = pending
        again = request_service.create!(key: key, resource_id: source.id, idempotency_key: 'synthetic-review').sole
        expect(again.id).to eq(first.id)
        expect(JrcApprovals::Request.where(account: account)).to contain_exactly(first)
        expect(JrcApprovals::AuditEvent.where(request_id: first.id, event_type: 'request_created').count).to eq(1)
      end
    end
  end

  it 'requires an explicit issuer mapping without making an artificial company or grant' do
    unit.update!(settings: {})
    account.jrc_crm_user_business_units.create!(user: author.user, scope: 'GROUP', active: true, structure_managed: true)
    expect { described_class.capture(unit, author.user) }.to raise_error(JrcApprovals::Error, 'EXPLICIT_APPROVAL_SCOPE_REQUIRED')
    expect(account.master_companies.count).to eq(1)
  end

  it 'refuses audit visibility after audit_logs is disabled' do
    unit
    account.disable_features!('audit_logs')
    expect { described_class.capture(unit, author.user) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
