// Presentation of native rights only. An aggregate manage grant is never split
// into new create, edit or delete capabilities by the matrix.
export const nativeRoleAction = permission => {
  if (/_view(?:_all)?$/.test(permission)) return 'view';
  if (/_create$/.test(permission)) return 'create';
  if (/_(?:edit|update)$/.test(permission)) return 'edit';
  if (/_delete$/.test(permission)) return 'delete';
  if (/_export$/.test(permission)) return 'export';
  if (/_(?:approve|decide)$/.test(permission)) return 'approve';
  if (/_publish$/.test(permission)) return 'publish';
  if (/_manage$/.test(permission)) return 'manage';
  return 'other';
};

export const nativeRoleActions = Object.freeze([
  'view',
  'create',
  'edit',
  'delete',
  'export',
  'approve',
  'publish',
  'manage',
  'other',
]);
