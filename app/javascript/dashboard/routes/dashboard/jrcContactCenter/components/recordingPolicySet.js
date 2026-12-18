export const policyCategories = [
  'queue_ids',
  'team_ids',
  'ivr_ids',
  'extension_ids',
  'call_types',
];

export const clientPolicyCategories = [...policyCategories, 'company_ids'];

export const categoriesForPolicy = (version = 3) =>
  version === 4 ? clientPolicyCategories : policyCategories;

export const blankPolicyCriteria = (version = 3) =>
  Object.fromEntries(categoriesForPolicy(version).map(key => [key, []]));

export const wholeUnitPolicy = row =>
  Object.values(row.criteria).every(values => values.length === 0);

export const editablePolicySet = initial => {
  if ([3, 4].includes(initial?.schema_version)) {
    return {
      schema_version: initial.schema_version,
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

export const newRecordingPolicy = (initial, version = 3) => ({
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
    ...blankPolicyCriteria(version),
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

export const upgradeClientCompanyCriteria = editable => ({
  schema_version: 4,
  policies: editable.policies.map(row => ({
    ...JSON.parse(JSON.stringify(row)),
    criteria: {
      ...row.criteria,
      company_ids: [...(row.criteria.company_ids || [])],
    },
    whole_unit_confirmed: false,
  })),
});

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

export const policySetPayload = editable => {
  const version = editable.schema_version ?? 3;
  if (![3, 4].includes(version)) throw new Error('Invalid policy schema');
  const categories = categoriesForPolicy(version);
  const policies = editable.policies.map(row => {
    if (
      !samePolicySet(
        Object.keys(row.criteria).sort(),
        [...categories].sort()
      ) ||
      !categories.every(key => Array.isArray(row.criteria[key])) ||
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
        categories.map(key => [key, [...row.criteria[key]].sort()])
      ),
      whole_unit_confirmed: row.whole_unit_confirmed,
    };
  });
  return {
    schema_version: version,
    policies: policies.sort(
      (a, b) => a.priority - b.priority || a.id.localeCompare(b.id)
    ),
  };
};

export const checkedPolicySetResponse = (data, accountId, unitId, payload) => {
  if (
    data.account_id !== String(accountId) ||
    data.unit_id !== String(unitId) ||
    data.applied !== false ||
    data.provider_state !== 'not_verified' ||
    !/^[a-f0-9]{64}$/.test(data.revision) ||
    ![3, 4].includes(data.draft?.schema_version) ||
    data.draft.scope_snapshot?.account_id !== String(accountId) ||
    data.draft.scope_snapshot?.unit_id !== String(unitId) ||
    !/^[a-f0-9]{64}$/.test(data.draft.criteria_revision)
  ) {
    throw new Error('Invalid native policy identity');
  }
  const actual = policySetPayload({
    schema_version: data.draft.schema_version,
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
