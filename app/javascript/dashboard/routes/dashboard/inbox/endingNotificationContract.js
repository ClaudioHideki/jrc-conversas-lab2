const identifier = value =>
  typeof value === 'string' && /^[1-9]\d{0,18}$/.test(value);
const timestamp = value =>
  typeof value === 'string' &&
  value.length <= 40 &&
  Number.isFinite(Date.parse(value));
const results = [
  'authorization_denied',
  'reference_unavailable',
  'recipient_unassigned',
  'deactivated',
  'operation_unavailable',
  'delivery_failure',
];
const fields = [
  'attempt_count',
  'delivered_at',
  'id',
  'last_attempted_at',
  'result_code',
  'review',
  'state',
];

export const validEndingNotification = (value, executionId) => {
  if (!value || Array.isArray(value) || typeof value !== 'object') return false;
  if (JSON.stringify(Object.keys(value).sort()) !== JSON.stringify(fields))
    return false;
  if (
    !identifier(value.id) ||
    !identifier(executionId) ||
    !Number.isSafeInteger(value.attempt_count) ||
    value.attempt_count < 0 ||
    value.attempt_count > 2147483647
  )
    return false;
  if (value.last_attempted_at !== null && !timestamp(value.last_attempted_at))
    return false;
  if (value.state === 'pending') {
    if (value.result_code !== null || value.delivered_at !== null) return false;
    if ((value.attempt_count === 0) !== (value.last_attempted_at === null))
      return false;
  } else if (value.state === 'delivered') {
    if (
      value.result_code !== 'completed' ||
      value.attempt_count === 0 ||
      !timestamp(value.delivered_at) ||
      !timestamp(value.last_attempted_at)
    )
      return false;
  } else if (['failed', 'blocked'].includes(value.state)) {
    if (
      !results.includes(value.result_code) ||
      value.delivered_at !== null ||
      value.attempt_count === 0 ||
      !timestamp(value.last_attempted_at)
    )
      return false;
  } else return false;
  if (value.review === null) return true;
  if (
    !['failed', 'blocked'].includes(value.state) ||
    value.result_code === 'deactivated'
  )
    return false;
  const review = value.review;
  return Boolean(
    review &&
      typeof review === 'object' &&
      !Array.isArray(review) &&
      JSON.stringify(Object.keys(review).sort()) ===
        JSON.stringify([
          'expected_execution_id',
          'expected_lock_version',
          'expected_result_code',
        ]) &&
      review.expected_execution_id === executionId &&
      Number.isSafeInteger(review.expected_lock_version) &&
      review.expected_lock_version >= 0 &&
      review.expected_lock_version <= 2147483647 &&
      review.expected_result_code === value.result_code
  );
};
