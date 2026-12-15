export const policyCategories = [
  'queue_ids',
  'team_ids',
  'ivr_ids',
  'extension_ids',
  'call_types',
];

export const blankPolicyCriteria = () =>
  Object.fromEntries(policyCategories.map(key => [key, []]));

export const wholeUnitPolicy = row =>
  policyCategories.every(key => row.criteria[key].length === 0);

export const editablePolicySet = initial => {
  if (initial?.schema_version === 3) {
    return {
      schema_version: 3,
      policies: initial.policies.map(row => ({
        ...JSON.parse(JSON.stringify(row)),
        priority: String(row.priority),
        retention_days:
          row.retention_days === null ? '' : String(row.retention_days),
        whole_unit_confirmed: false,
      })),
    };
  }
  return { schema_version: 3, policies: [] };
};

export const newRecordingPolicy = initial => ({
  id: crypto.randomUUID(),
  name: '',
  priority: '',
  active: false,
  mode: initial?.mode || '',
  notice: initial?.notice || '',
  retention_days:
    initial?.retention_days === null || initial?.retention_days === undefined
      ? ''
      : String(initial.retention_days),
  criteria: {
    ...blankPolicyCriteria(),
    queue_ids:
      initial?.queue_scope === 'selected_queues' ? [...initial.queue_ids] : [],
  },
  whole_unit_confirmed: false,
});

const integer = (value, positive = false) =>
  typeof value === 'string' &&
  /^-?\d+$/.test(value) &&
  Number.isSafeInteger(Number(value)) &&
  (!positive || Number(value) > 0);

export const policySetPayload = editable => {
  const policies = editable.policies.map(row => {
    if (
      !row.name.trim() ||
      row.name.trim().length > 160 ||
      !integer(row.priority) ||
      !['automatic', 'on_demand'].includes(row.mode) ||
      typeof row.active !== 'boolean' ||
      (row.retention_days !== '' && !integer(row.retention_days, true)) ||
      row.whole_unit_confirmed !== wholeUnitPolicy(row) ||
      row.notice.length > 1000
    ) {
      throw new Error('Invalid local policy input');
    }
    return {
      id: row.id,
      name: row.name.trim(),
      priority: Number(row.priority),
      active: row.active,
      mode: row.mode,
      notice: row.notice,
      retention_days:
        row.retention_days === '' ? null : Number(row.retention_days),
      criteria: Object.fromEntries(
        policyCategories.map(key => [key, [...row.criteria[key]].sort()])
      ),
      whole_unit_confirmed: row.whole_unit_confirmed,
    };
  });
  return {
    schema_version: 3,
    policies: policies.sort(
      (a, b) => a.priority - b.priority || a.id.localeCompare(b.id)
    ),
  };
};

const canonical = value => {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object')
    return Object.fromEntries(
      Object.keys(value)
        .sort()
        .map(key => [key, canonical(value[key])])
    );
  return value;
};

export const samePolicySet = (first, second) =>
  JSON.stringify(canonical(first)) === JSON.stringify(canonical(second));

export const checkedPolicySetResponse = (data, accountId, unitId, payload) => {
  if (
    data.account_id !== String(accountId) ||
    data.unit_id !== String(unitId) ||
    data.applied !== false ||
    data.provider_state !== 'not_verified' ||
    !/^[a-f0-9]{64}$/.test(data.revision) ||
    data.draft?.schema_version !== 3 ||
    data.draft.scope_snapshot?.account_id !== String(accountId) ||
    data.draft.scope_snapshot?.unit_id !== String(unitId) ||
    !/^[a-f0-9]{64}$/.test(data.draft.criteria_revision)
  ) {
    throw new Error('Invalid native policy identity');
  }
  const actual = policySetPayload({
    policies: data.draft.policies.map(row => ({
      ...row,
      priority: String(row.priority),
      retention_days:
        row.retention_days === null ? '' : String(row.retention_days),
    })),
  });
  if (payload && !samePolicySet(actual, payload))
    throw new Error('Native policy response differs from reviewed input');
  return data;
};
