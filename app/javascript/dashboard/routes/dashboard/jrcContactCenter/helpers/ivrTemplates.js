// Editing structures only: never carry account IDs, queue grants, timings or provider settings.
export const IVR_TEMPLATE_KEYS = ['queue', 'menu', 'calendar'];

export const createIvrTemplate = kind => {
  const queue = { id: 'queue', type: 'queue', queue_id: '' };
  const end = { id: 'end', type: 'end' };
  if (kind === 'queue')
    return { schema_version: 1, start: 'queue', nodes: [queue] };
  if (kind === 'menu')
    return {
      schema_version: 1,
      start: 'menu',
      nodes: [
        {
          id: 'menu',
          type: 'menu',
          timeout_seconds: '',
          max_attempts: '',
          options: [
            { digit: '1', target: 'queue' },
            { digit: '2', target: 'other_queue' },
          ],
          on_timeout: 'end',
          on_invalid: 'end',
        },
        queue,
        { id: 'other_queue', type: 'queue', queue_id: '' },
        end,
      ],
    };
  if (kind === 'calendar')
    return {
      schema_version: 3,
      start: 'calendar',
      nodes: [
        {
          id: 'calendar',
          type: 'calendar',
          calendar_reference: null,
          on_open: 'queue',
          on_closed: 'end',
        },
        queue,
        end,
      ],
    };
  throw new Error('invalid_ivr_template');
};
