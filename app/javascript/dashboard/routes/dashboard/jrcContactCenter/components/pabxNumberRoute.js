const types = new Map([
  ['Q', 'queues'],
  ['R', 'extensions'],
  ['U', 'ivr'],
  ['A', 'audio'],
  ['T', 'hours'],
  ['P', 'custom'],
]);

// A route type alone cannot select the destination in the editor.
export const numberRoute = row => {
  if (row.destination) return row.destination;
  const target = types.get(row.route_kind);
  const via = types.get(row.via);
  if (target && via && target !== via) return null;
  return target || via;
};

export const routeIcons = {
  queues: 'i-lucide-users',
  extensions: 'i-lucide-phone',
  ivr: 'i-lucide-workflow',
  audio: 'i-lucide-volume-2',
  hours: 'i-lucide-clock',
  custom: 'i-lucide-calendar-clock',
};
