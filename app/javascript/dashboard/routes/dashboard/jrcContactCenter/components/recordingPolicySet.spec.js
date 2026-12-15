import { describe, expect, it } from 'vitest';
import {
  blankPolicyCriteria,
  checkedPolicySetResponse,
  editablePolicySet,
  newRecordingPolicy,
  policySetPayload,
  samePolicySet,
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
});
