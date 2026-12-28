const errors = new Map([
  ['disabled', 'DISABLED'],
  ['unconfigured', 'UNCONFIGURED'],
  ['invalid', 'INVALID'],
  ['mismatch', 'MISMATCH'],
]);

// A saved list is not evidence that the provider answered this request.
export function catalogError(data, accountId, { unitId, remote, queues } = {}) {
  if (String(data?.account_id) !== String(accountId)) return 'DENIED';
  if (data.state !== 'ok') return errors.get(data.state) || 'UNAVAILABLE';
  if (unitId && data.unit_id !== unitId) return 'DENIED';
  if (!Array.isArray(data.items)) return 'INVALID';
  if ((!remote || queues) && !Array.isArray(data.units)) return 'INVALID';
  if (remote && !Number.isFinite(Date.parse(data.observed_at)))
    return 'INVALID';
  if (queues && !Array.isArray(data.missing)) return 'INVALID';
  return '';
}
