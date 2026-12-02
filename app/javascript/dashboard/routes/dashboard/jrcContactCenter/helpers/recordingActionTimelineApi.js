/* global axios */
import { validEndingNotification } from '../../inbox/endingNotificationContract';

export const timelineSources = [
  'analysis',
  'reviews',
  'tasks',
  'tickets',
  'relationship',
  'automations',
  'notifications',
];

const identifier = value =>
  typeof value === 'string' &&
  /^[1-9]\d{0,18}$/.test(value) &&
  !/[^0-9]/.test(value) &&
  (value.length < 19 || value <= '9223372036854775807');
const requestId = value => {
  if (typeof value === 'number' && !Number.isSafeInteger(value))
    throw new TypeError('Unsafe timeline identifier');
  if (!identifier(String(value)))
    throw new TypeError('Invalid timeline identifier');
  return String(value);
};
const text = (value, length = 5000) =>
  typeof value === 'string' && value.length <= length;
const timestamp = value =>
  typeof value === 'string' &&
  /^\d{4}-\d{2}-\d{2}T/.test(value) &&
  Number.isFinite(Date.parse(value));
const actor = value =>
  value &&
  ['user', 'account_user', 'service', 'unknown'].includes(value.kind) &&
  (value.id === null || identifier(value.id)) &&
  (value.name === null || text(value.name));
const target = value =>
  value === null ||
  (value &&
    identifier(value.id) &&
    [
      'project_task',
      'service_desk_ticket',
      'crm_activity',
      'crm_lead',
      'relationship_action',
    ].includes(value.kind) &&
    (value.kind !== 'project_task' || identifier(value.project_id)));
const state = value =>
  value === null ||
  (value &&
    text(value.title) &&
    (value.status === null || text(value.status, 200)) &&
    (value.assignee === null ||
      (identifier(value.assignee?.id) && text(value.assignee?.name))) &&
    (value.due_at === null || timestamp(value.due_at)) &&
    (value.due_on === null || /^\d{4}-\d{2}-\d{2}$/.test(value.due_on)));
const eventTypes = {
  analysis: ['analysis'],
  reviews: ['review'],
  tasks: [
    'task_created',
    'task_updated',
    'task_moved',
    'task_completed',
    'task_reassigned',
    'task_event',
  ],
  tickets: ['ticket_event'],
  relationship: ['relationship_event'],
  automations: ['automation_attempt'],
  notifications: ['notification_delivery'],
};
const validEvent = (row, source) =>
  row &&
  text(row.id, 100) &&
  /^[a-z]+:[a-z0-9:]+$/.test(row.id) &&
  eventTypes[source].includes(row.event_type) &&
  text(row.native_event, 150) &&
  (timestamp(row.occurred_at) ||
    (source === 'analysis' && row.occurred_at === null)) &&
  actor(row.actor) &&
  (row.correlation_id === null || text(row.correlation_id, 255)) &&
  target(row.target) &&
  state(row.current) &&
  (row.target !== null || row.current === null) &&
  (source === 'notifications'
    ? row.target !== null &&
      ['pending', 'failed', 'blocked', 'delivered'].includes(
        row.notification_state
      )
    : row.notification_state === undefined) &&
  (source !== 'automations' ||
    (text(row.outcome, 100) &&
      (row.result_code === null || text(row.result_code, 100)) &&
      (row.finished_at === null || timestamp(row.finished_at)))) &&
  (row.notification === undefined ||
    (source === 'automations' &&
      row.target !== null &&
      identifier(row.execution_id) &&
      row.notification?.review === null &&
      validEndingNotification(row.notification, row.execution_id)));

export const validTimelinePage = (body, scope, source, page) => {
  if (!timelineSources.includes(source)) return false;
  const meta = body?.meta;
  const valid =
    body?.contract_version === 1 &&
    body.account_id === String(scope.accountId) &&
    identifier(body.user_id) &&
    body.recording_id === String(scope.recordingId) &&
    body.call_session_id === String(scope.callSessionId) &&
    body.call_id === scope.callId &&
    body.source === source &&
    body.coverage ===
      (source === 'analysis'
        ? 'latest_analysis_only'
        : 'authorized_native_events') &&
    text(body.timezone, 100) &&
    Array.isArray(body.items) &&
    body.items.length <= 20 &&
    body.items.every(row => validEvent(row, source)) &&
    new Set(body.items.map(row => row.id)).size === body.items.length &&
    meta?.page === page &&
    meta.per_page === 20 &&
    Number.isSafeInteger(meta.total) &&
    meta.total >= 0 &&
    meta.pages === Math.ceil(meta.total / 20) &&
    body.items.length ===
      Math.min(20, Math.max(0, meta.total - (page - 1) * 20));
  if (!valid) return false;
  try {
    new Intl.DateTimeFormat('pt-BR', { timeZone: body.timezone }).format();
    return true;
  } catch {
    return false;
  }
};

export default {
  page(accountId, recordingId, source, page = 1, options = {}) {
    if (!timelineSources.includes(source) || !Number.isSafeInteger(page))
      throw new TypeError('Invalid timeline source or page');
    if (page < 1 || page > 1000000)
      throw new TypeError('Invalid timeline page');
    return axios.get(
      `/api/v1/accounts/${requestId(accountId)}/jrc_contact_center/recordings/${requestId(recordingId)}/action_timeline`,
      { params: { source, page }, signal: options.signal, timeout: 20000 }
    );
  },
};
