import { describe, expect, it } from 'vitest';
import {
  configurationAuditEvidence,
  configurationReviewEvidence,
} from '../configurationAuditEvidence';

const request = () => ({
  id: 20,
  resource_id: 4,
  resource_type: 'JrcContactCenter::Unit',
  module_key: 'contact_center',
  event_key: 'unit_configuration',
  origin: {
    kind: 'contact_center_configuration',
    audit_event_id: 29,
    audit_sha256: 'a'.repeat(64),
    configuration_revision: 'b'.repeat(64),
    local_only: true,
    provider_confirmed: false,
  },
});
const data = () => ({
  account_id: '1',
  item: {
    id: 29,
    resource_id: 4,
    native_resource_type: 'JrcContactCenter::Unit',
    audit_sha256: 'a'.repeat(64),
    result: 'recorded_locally',
    before: { name: 'Antes', code: 'UNCHANGED', status: 'active' },
    after: { name: 'Depois', code: 'UNCHANGED', timezone: 'UTC' },
  },
});
describe('authorized physical audit bound to the immutable approval', () => {
  it('returns the exact changed values and preserves additions and removals', () => {
    expect(configurationAuditEvidence(data(), request(), 1)).toEqual([
      { key: 'name', before: 'Antes', after: 'Depois' },
      { key: 'status', before: 'active', after: undefined },
      { key: 'timezone', before: undefined, after: 'UTC' },
    ]);
  });
  it.each([
    { account_id: '2' },
    { item: { ...data().item, id: 30 } },
    { item: { ...data().item, resource_id: 5 } },
    {
      item: { ...data().item, native_resource_type: 'JrcContactCenter::Queue' },
    },
    { item: { ...data().item, audit_sha256: 'c'.repeat(64) } },
    { item: { ...data().item, result: 'provider_applied' } },
    { item: { ...data().item, before: [] } },
    { item: { ...data().item, after: undefined } },
  ])('rejects foreign, malformed, changed or unproven evidence %j', patch => {
    expect(() =>
      configurationAuditEvidence({ ...data(), ...patch }, request(), 1)
    ).toThrow();
  });
  it('handles actual creation without inventing prior values', () => {
    const value = data();
    value.item.before = null;
    value.item.after = { name: 'Nova' };
    expect(configurationAuditEvidence(value, request(), '1')).toEqual([
      { key: 'name', before: undefined, after: 'Nova' },
    ]);
  });
  it('does not accept an invalid origin just because an audit ID happens to match', () => {
    const source = request();
    source.origin.local_only = false;
    expect(() => configurationAuditEvidence(data(), source, 1)).toThrow();
  });
});

describe('native review metadata remains distinct from provider application', () => {
  const value = () => ({
    schema_version: 1,
    prepared_locally: true,
    provider_applied: false,
    base_audit_id: 28,
    actor_member_id: 3,
    justification: 'SYNTHETIC explicit need',
    impact: {
      queues: 1,
      configured_memberships: 0,
      team_queue_links: 0,
      local_ivrs_in_unit: 0,
      provider_state: 'not_verified',
      provider_applied: false,
    },
  });
  it('keeps legacy audits without inventing review metadata', () => {
    expect(configurationReviewEvidence({})).toBeNull();
  });
  it('returns the actual recorded reason and configured local reference counts', () => {
    const review = configurationReviewEvidence({
      configuration_review: value(),
    });
    expect(review.justification).toBe('SYNTHETIC explicit need');
    expect(review.configuredReferences).toEqual([
      { key: 'queues', count: 1 },
      { key: 'configured_memberships', count: 0 },
      { key: 'team_queue_links', count: 0 },
      { key: 'local_ivrs_in_unit', count: 0 },
    ]);
  });
  it.each([
    { provider_applied: true },
    { prepared_locally: false },
    { justification: '' },
    { base_audit_id: 0 },
    { impact: { ...value().impact, queues: -1 } },
    { impact: { ...value().impact, configured_memberships: '2' } },
    { impact: { ...value().impact, provider_state: 'applied' } },
  ])('refuses malformed or externally asserted metadata %j', patch => {
    expect(() =>
      configurationReviewEvidence({
        configuration_review: { ...value(), ...patch },
      })
    ).toThrow();
  });
});
