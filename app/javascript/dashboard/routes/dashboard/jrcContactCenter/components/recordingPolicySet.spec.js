import { describe, expect, it } from 'vitest';
import {
  blankPolicyCriteria,
  checkedPolicySetResponse,
  editablePolicySet,
  newRecordingPolicy,
  policySetPayload,
  samePolicySet,
  upgradeClientCompanyCriteria,
} from './recordingPolicySet';

const row = () => ({
  id: '11111111-1111-4111-8111-111111111111',
  name: 'SYNTHETIC policy',
  priority: '0',
  active: true,
  mode: 'on_demand',
  notice: 'SYNTHETIC notice',
  retention_days: '',
  criteria: blankPolicyCriteria(),
  whole_unit_confirmed: true,
});
const payload = () => policySetPayload({ policies: [row()] });
const response = () => ({
  account_id: '1',
  unit_id: '7',
  revision: 'a'.repeat(64),
  applied: false,
  provider_state: 'not_verified',
  draft: {
    ...payload(),
    criteria_revision: 'b'.repeat(64),
    scope_snapshot: { account_id: '1', unit_id: '7' },
  },
});

describe('Native recording policy set boundary', () => {
  it('keeps zero, negative priorities and empty optional retention without defaults', () => {
    expect(payload().policies[0]).toMatchObject({
      priority: 0,
      retention_days: null,
    });
    expect(
      policySetPayload({ policies: [{ ...row(), priority: '-10' }] })
        .policies[0].priority
    ).toBe(-10);
    const fresh = newRecordingPolicy();
    expect(fresh).toMatchObject({
      name: '',
      priority: '',
      mode: '',
      active: false,
      whole_unit_confirmed: false,
    });
  });

  it.each(['', '0.5', '1e2', 'false', '9007199254740992'])(
    'rejects an ambiguous priority %s',
    priority => {
      expect(() =>
        policySetPayload({ policies: [{ ...row(), priority }] })
      ).toThrow();
    }
  );

  it('requires a fresh whole-unit confirmation and preserves loaded objects', () => {
    const original = response().draft;
    const snapshot = JSON.stringify(original);
    const edit = editablePolicySet(original);
    expect(edit.policies[0].whole_unit_confirmed).toBe(false);
    expect(() => policySetPayload(edit)).toThrow();
    edit.policies[0].whole_unit_confirmed = true;
    expect(policySetPayload(edit)).toEqual(payload());
    expect(JSON.stringify(original)).toBe(snapshot);
  });

  it('keeps categories separate and never converts AND into a flattened list', () => {
    const candidate = row();
    candidate.criteria.queue_ids = ['11', '12'];
    candidate.criteria.team_ids = ['3'];
    candidate.whole_unit_confirmed = false;
    const actual = policySetPayload({ policies: [candidate] });
    expect(actual.policies[0].criteria).toEqual({
      queue_ids: ['11', '12'],
      team_ids: ['3'],
      ivr_ids: [],
      extension_ids: [],
      call_types: [],
    });
  });

  it('checks the exact native account, unit, provider state, revision and saved content', () => {
    expect(checkedPolicySetResponse(response(), 1, '7', payload())).toEqual(
      response()
    );
    const changed = [
      { account_id: '2' },
      { unit_id: '8' },
      { applied: true },
      { provider_state: 'applied' },
      { revision: false },
    ];
    changed.forEach(patch =>
      expect(() =>
        checkedPolicySetResponse({ ...response(), ...patch }, 1, '7', payload())
      ).toThrow()
    );
    const foreign = response();
    foreign.draft.scope_snapshot.unit_id = '8';
    expect(() =>
      checkedPolicySetResponse(foreign, 1, '7', payload())
    ).toThrow();
    const wrong = response();
    wrong.draft.policies[0].priority = -1;
    expect(() => checkedPolicySetResponse(wrong, 1, '7', payload())).toThrow();
  });

  it('compares object fields independently of insertion order without ignoring any policy changes', () => {
    const first = payload();
    const second = { policies: first.policies, schema_version: 3 };
    expect(samePolicySet(first, second)).toBe(true);
    expect(samePolicySet(first, { ...second, policies: [] })).toBe(false);
  });
  it('upgrades to client criteria only explicitly without mutating the stored schema-three document', () => {
    const original = editablePolicySet(response().draft);
    const snapshot = JSON.stringify(original);
    const upgraded = upgradeClientCompanyCriteria(original);
    expect(upgraded.schema_version).toBe(4);
    expect(upgraded.policies[0].criteria.company_ids).toEqual([]);
    expect(JSON.stringify(original)).toBe(snapshot);
    expect(payload().schema_version).toBe(3);
    expect(payload().policies[0].criteria).not.toHaveProperty('company_ids');
  });

  it('serializes client OR values as a separate AND category and never fills them from issuer IDs', () => {
    const candidate = upgradeClientCompanyCriteria({ policies: [row()] });
    candidate.policies[0].criteria.company_ids = ['42', '41'];
    const actual = policySetPayload(candidate);
    expect(actual.schema_version).toBe(4);
    expect(actual.policies[0].criteria.company_ids).toEqual(['41', '42']);
    expect(actual.policies[0].whole_unit_confirmed).toBe(false);
    expect(actual.policies[0].criteria.queue_ids).toEqual([]);
    expect(newRecordingPolicy(null, 4).criteria.company_ids).toEqual([]);
  });

  it('rejects implicit schema changes, missing client categories and unknown categories', () => {
    const old = { schema_version: 3, policies: [row()] };
    old.policies[0].criteria.company_ids = ['41'];
    expect(() => policySetPayload(old)).toThrow();
    expect(() =>
      policySetPayload({ schema_version: 4, policies: [row()] })
    ).toThrow();
    expect(() =>
      policySetPayload({ schema_version: 5, policies: [] })
    ).toThrow();
  });

  it('checks schema-four response identity and refuses an altered company selection', () => {
    const candidate = upgradeClientCompanyCriteria({ policies: [row()] });
    candidate.policies[0].criteria.company_ids = ['41'];
    const actual = policySetPayload(candidate);
    const data = response();
    data.draft = JSON.parse(JSON.stringify({ ...data.draft, ...actual }));
    expect(checkedPolicySetResponse(data, '1', '7', actual)).toEqual(data);
    data.draft.policies[0].criteria.company_ids = ['42'];
    expect(actual.policies[0].criteria.company_ids).toEqual(['41']);
    expect(() => checkedPolicySetResponse(data, '1', '7', actual)).toThrow();
  });
});
