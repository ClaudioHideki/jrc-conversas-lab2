import { validConfigurationOrigin } from './configurationOriginPresentation';

const objectOrNull = value =>
  value === null || (typeof value === 'object' && !Array.isArray(value));

export const configurationAuditEvidence = (data, request, accountId) => {
  const item = data?.item;
  if (
    !validConfigurationOrigin(request) ||
    String(data?.account_id) !== String(accountId) ||
    !item ||
    item.id !== request.origin.audit_event_id ||
    item.resource_id !== request.resource_id ||
    item.native_resource_type !== request.resource_type ||
    item.audit_sha256 !== request.origin.audit_sha256 ||
    item.result !== 'recorded_locally' ||
    !objectOrNull(item.before) ||
    !objectOrNull(item.after)
  ) {
    throw new Error('Configuration audit does not match the immutable request');
  }
  const before = item.before || {};
  const after = item.after || {};
  return Object.keys({ ...before, ...after })
    .sort()
    .filter(key => JSON.stringify(before[key]) !== JSON.stringify(after[key]))
    .map(key => ({ key, before: before[key], after: after[key] }));
};

export const configurationReviewEvidence = item => {
  const value = item?.configuration_review;
  if (value === undefined) return null;
  const counts = [
    'queues',
    'configured_memberships',
    'team_queue_links',
    'local_ivrs_in_unit',
  ];
  if (
    value?.schema_version !== 1 ||
    value.prepared_locally !== true ||
    value.provider_applied !== false ||
    !Number.isSafeInteger(value.base_audit_id) ||
    value.base_audit_id <= 0 ||
    !Number.isSafeInteger(value.actor_member_id) ||
    value.actor_member_id <= 0 ||
    typeof value.justification !== 'string' ||
    !value.justification.trim() ||
    value.justification.length > 2000 ||
    value.impact?.provider_state !== 'not_verified' ||
    value.impact?.provider_applied !== false ||
    counts.some(
      key => !Number.isSafeInteger(value.impact[key]) || value.impact[key] < 0
    )
  ) {
    throw new Error('Malformed local configuration review');
  }
  return {
    justification: value.justification,
    baseAuditId: value.base_audit_id,
    configuredReferences: counts.map(key => ({
      key,
      count: value.impact[key],
    })),
  };
};
