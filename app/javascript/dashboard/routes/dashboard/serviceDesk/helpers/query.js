import { canonicalId } from './access.js';
export class QueryError extends Error {}
const idFields = [
  'unit_id',
  'operator_company_id',
  'status_id',
  'priority_id',
  'category_id',
  'queue_id',
  'assignee_id',
  'team_id',
  'company_id',
  'customer_segment_id',
  'customer_company_id',
];
const fields = new Set([
  'q',
  'page',
  'per_page',
  'mine',
  'source',
  'sort',
  'phase',
  'assignment',
  'attention',
  'created_from',
  'created_to',
  ...idFields,
]);
const scalar = value => typeof value === 'string' || typeof value === 'number';
export function normalizeQuery(query = {}, resource = null) {
  const result = { page: 1, per_page: 20 };
  Object.entries(query).forEach(([key, value]) => {
    if (key === 'company_id' && resource !== 'requesters')
      throw new QueryError('Company filter requires requesters');
    if (
      key === 'team_id' &&
      ![null, 'tickets', 'assignees', 'dashboard', 'reports'].includes(resource)
    )
      throw new QueryError('Unknown filter');
    if (!fields.has(key) && !(resource === 'assignees' && key === 'team_id'))
      throw new QueryError('Unknown filter');
    if (value === '' || value === undefined || value === null) return;
    if (
      ['customer_segment_id', 'customer_company_id'].includes(key) &&
      ![null, 'tickets', 'dashboard', 'reports'].includes(resource)
    )
      throw new QueryError('Customer filters require a ticket query');
    if (!scalar(value)) throw new QueryError('Invalid filter');
    if (idFields.includes(key) || key === 'team_id') {
      const parsed = canonicalId(value);
      if (!parsed) throw new QueryError('Invalid identifier');
      result[key] = parsed;
    } else if (['page', 'per_page'].includes(key)) {
      if (!/^[1-9]\d*$/.test(String(value)))
        throw new QueryError('Invalid pagination');
      const number = Number(value);
      if (
        !Number.isSafeInteger(number) ||
        number > (key === 'per_page' ? 100 : 1000000)
      )
        throw new QueryError('Invalid pagination');
      result[key] = number;
    } else if (['created_from', 'created_to'].includes(key)) {
      if (
        typeof value !== 'string' ||
        !/^\d{4}-\d{2}-\d{2}$/.test(value) ||
        !Number.isFinite(Date.parse(`${value}T00:00:00Z`)) ||
        new Date(`${value}T00:00:00Z`).toISOString().slice(0, 10) !== value
      )
        throw new QueryError('Invalid date');
      result[key] = value;
    } else if (key === 'mine') {
      if (String(value) !== 'true')
        throw new QueryError('Invalid personal filter');
      result.mine = 'true';
    } else if (key === 'phase') {
      if (
        ![
          'active',
          'open',
          'waiting',
          'resolved',
          'closed',
          'cancelled',
          'finished',
          'archived',
        ].includes(value)
      )
        throw new QueryError('Invalid phase');
      result.phase = value;
    } else if (key === 'assignment') {
      if (value !== 'unassigned') throw new QueryError('Invalid assignment');
      result.assignment = value;
    } else if (key === 'sort') {
      if (
        !['updated_at_desc', 'created_at_desc', 'created_at_asc'].includes(
          value
        )
      )
        throw new QueryError('Invalid order');
      result.sort = value;
    } else {
      if (String(value).length > (key === 'q' ? 200 : 40))
        throw new QueryError('Filter too long');
      result[key] = String(value).trim();
    }
  });
  if (
    result.created_from &&
    result.created_to &&
    result.created_from > result.created_to
  )
    throw new QueryError('Invalid date range');
  if (result.mine && result.assignment)
    throw new QueryError('Incompatible personal filter');
  return result;
}
export function queryWithinContext(query, context) {
  const units = context?.units || [];
  if (query.unit_id && !units.some(unit => unit.id === query.unit_id))
    return false;
  if (
    query.operator_company_id &&
    !units.some(unit => unit.operator_company.id === query.operator_company_id)
  )
    return false;
  if (
    query.unit_id &&
    query.operator_company_id &&
    !units.some(
      unit =>
        unit.id === query.unit_id &&
        unit.operator_company.id === query.operator_company_id
    )
  )
    return false;
  return true;
}
export function routeQuery(query) {
  return Object.fromEntries(
    Object.entries(normalizeQuery(query)).filter(([, value]) => value !== '')
  );
}
