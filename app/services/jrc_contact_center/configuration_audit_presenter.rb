# frozen_string_literal: true

class JrcContactCenter::ConfigurationAuditPresenter
  REVIEW_FIELDS = %w[schema_version prepared_locally provider_applied base_audit_id actor_member_id justification impact].freeze
  IVR_RESTORATION_FIELDS = %w[schema_version local_only provider_applied source_version_id source_revision source_sha256
                              base_revision justification request_id].freeze
  IMPACT_FIELDS = %w[queues configured_memberships team_queue_links local_ivrs_in_unit provider_state provider_applied].freeze

  attr_reader :actors

  def initialize(account:, records:, context: nil)
    raise ActiveRecord::RecordNotFound if context && context.fetch(:account).id != account.id

    @policy_visibility = JrcContactCenter::RecordingPolicyAuditVisibility.new(context: context)
    names = account.users.where(id: records.where(user_type: 'User').reselect(:user_id)).order(:id).pluck(:id, :name)
    @actor_names = names.to_h
    @actors = names.map { |id, name| { id: id, name: name } }
  end

  def call(record)
    changes = record.audited_changes
    attributes, omitted = @policy_visibility.call(changes['attributes'] || role_attributes(changes))
    payload = {
      id: record.id, native_resource_type: record.auditable_type,
      audit_sha256: JrcServiceDesk::CanonicalJson.digest(changes),
      created_at: record.created_at, actor_id: record.user_id, actor_name: record.user_type == 'User' ? @actor_names[record.user_id] : nil,
      resource_type: JrcContactCenter::ConfigurationAuditQuery.resource_key(record),
      resource_id: record.auditable_id, operation: record.action, revision: record.version,
      correlation_id: record.request_uuid, before: attributes.first, after: attributes.last,
      scopes: changes['cc_scope'], omitted_fields: (changes.fetch('omitted_fields', []) + omitted).uniq, result: 'recorded_locally'
    }
    payload.merge(audit_context(changes))
  end

  private

  def audit_context(changes)
    manager_review(changes).merge(copy_lineage(changes)).merge(review_context(changes)).merge(ivr_restoration(changes))
  end

  def ivr_restoration(changes)
    value = changes['ivr_local_restoration']
    return {} unless value.is_a?(Hash)

    { ivr_local_restoration: value.slice(*IVR_RESTORATION_FIELDS) }
  end

  def manager_review(changes)
    value = changes['manager_review']
    return {} unless value.is_a?(Hash)

    { manager_review: value.slice(*JrcContactCenter::TeamRosterWithdrawalReview::AUDIT_FIELDS) }
  end

  def review_context(changes)
    review = changes['configuration_review']
    return {} unless review.is_a?(Hash) && review['impact'].is_a?(Hash)

    value = review.slice(*REVIEW_FIELDS)
    value['impact'] = review.fetch('impact').slice(*IMPACT_FIELDS)
    { configuration_review: value }
  end

  def copy_lineage(changes)
    value = changes['audio_copy']
    return {} unless value.is_a?(Hash)

    { audio_copy: value.slice(*JrcContactCenter::AudioCopyOrigin::AUDIT_FIELDS) }
  end

  def role_attributes(changes)
    previous, current = changes.fetch('permissions')
    [{ 'permissions' => previous }, { 'permissions' => current }]
  end
end
