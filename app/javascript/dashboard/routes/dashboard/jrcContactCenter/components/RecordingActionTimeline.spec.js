import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API, { timelineSources } from '../helpers/recordingActionTimelineApi';
import RecordingActionTimeline from './RecordingActionTimeline.vue';

vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values) => `${key} ${JSON.stringify(values || {})}`,
  }),
}));
vi.mock('../helpers/recordingActionTimelineApi', async importOriginal => ({
  ...(await importOriginal()),
  default: { page: vi.fn() },
}));
enableAutoUnmount(afterEach);
const props = {
  accountId: '1',
  recordingId: '5',
  callSessionId: '7',
  callId: 'SYNTHETIC-call',
  authorityKey: 'current-profile',
};
const event = (id, changes = {}) => ({
  id: `task:${id}`,
  event_type: 'task_created',
  native_event: 'projects.task.created',
  occurred_at: '2026-11-30T12:00:00Z',
  actor: { kind: 'user', id: '4', name: 'SYNTHETIC author' },
  correlation_id: `SYNTHETIC-request-${id}`,
  target: { kind: 'project_task', id: '101', project_id: '9' },
  current: {
    title: 'SYNTHETIC native task',
    status: 'in_progress',
    assignee: { id: '6', name: 'SYNTHETIC current owner' },
    due_at: null,
    due_on: '2026-12-02',
  },
  ...changes,
});
const body = (source, items = [], page = 1, total = items.length) => ({
  contract_version: 1,
  account_id: '1',
  user_id: '4',
  recording_id: '5',
  call_session_id: '7',
  call_id: 'SYNTHETIC-call',
  source,
  timezone: 'America/Sao_Paulo',
  coverage:
    source === 'analysis' ? 'latest_analysis_only' : 'authorized_native_events',
  items,
  meta: { page, per_page: 20, total, pages: Math.ceil(total / 20) },
});
const review = () =>
  event(2, {
    id: 'review:2',
    event_type: 'review',
    native_event: 'review',
    occurred_at: '2026-11-30T13:00:00Z',
    target: null,
    current: null,
  });
const render = () =>
  mount(RecordingActionTimeline, {
    props,
    global: {
      stubs: {
        RouterLink: {
          name: 'RouterLink',
          props: ['to'],
          template: '<a><slot /></a>',
        },
      },
    },
  });
const deliveredAutomation = () =>
  event(1, {
    id: 'automation:typed:1',
    event_type: 'automation_attempt',
    native_event: 'create_task',
    outcome: 'succeeded',
    result_code: 'completed',
    finished_at: '2026-11-30T12:30:00Z',
    execution_id: '50',
    notification: {
      id: '51',
      state: 'delivered',
      result_code: 'completed',
      attempt_count: 1,
      last_attempted_at: '2026-11-30T12:45:00Z',
      delivered_at: '2026-11-30T12:45:00Z',
      review: null,
    },
  });
beforeEach(() => {
  vi.resetAllMocks();
  API.page.mockImplementation((_account, _record, source) =>
    Promise.resolve({
      data: body(source, source === 'tasks' ? [event(1)] : []),
    })
  );
});

describe('native recording action timeline', () => {
  it('merges separate audited notification events with native tasks in chronological order', async () => {
    const notice = event(2, {
      id: 'notice:2',
      event_type: 'notification_delivery',
      native_event: 'ending_notification.blocked',
      notification_state: 'blocked',
      occurred_at: '2026-11-30T13:00:00Z',
    });
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(
          source,
          source === 'notifications'
            ? [notice]
            : source === 'tasks'
              ? [event(1)]
              : []
        ),
      })
    );
    const wrapper = render();
    await flushPromises();
    const rows = wrapper.findAll('[data-timeline-event]');
    expect(rows).toHaveLength(2);
    expect(rows[0].get('[data-timeline-notification-event]').text()).toContain(
      '.ENDING_NOTIFICATIONS.BLOCKED'
    );
    expect(rows[1].find('[data-timeline-notification-event]').exists()).toBe(
      false
    );
    expect(wrapper.find('[data-review-ending-notification]').exists()).toBe(
      false
    );
  });

  it('refuses an unknown notification audit state without exposing its target', async () => {
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(
          source,
          source === 'notifications'
            ? [
                event(2, {
                  id: 'notice:2',
                  event_type: 'notification_delivery',
                  native_event: 'ending_notification.unknown',
                  notification_state: 'unknown',
                }),
              ]
            : []
        ),
      })
    );
    const wrapper = render();
    await flushPromises();
    const source = wrapper.get('[data-timeline-source="notifications"]');
    expect(source.find('[role="alert"]').exists()).toBe(true);
    expect(wrapper.find('[data-timeline-event]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC native task');
  });

  it('shows the authorized native notification state and recorded time without a retry action', async () => {
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(
          source,
          source === 'automations' ? [deliveredAutomation()] : []
        ),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-timeline-notification-state]').text()).toContain(
      '.ENDING_NOTIFICATIONS.DELIVERED'
    );
    expect(
      wrapper.get('[data-timeline-notification-time]').attributes('datetime')
    ).toBe('2026-11-30T12:45:00Z');
    expect(wrapper.get('[data-timeline-notification-time]').text()).toContain(
      '09:45'
    );
    expect(wrapper.find('[data-review-ending-notification]').exists()).toBe(
      false
    );
    expect(wrapper.findAll('form, input, textarea')).toHaveLength(0);
  });

  it('refuses retry authority inside the read-only recording notification contract', async () => {
    const row = deliveredAutomation();
    row.notification = {
      ...row.notification,
      state: 'failed',
      result_code: 'delivery_failure',
      delivered_at: null,
      review: {
        expected_execution_id: '50',
        expected_lock_version: 1,
        expected_result_code: 'delivery_failure',
      },
    };
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(source, source === 'automations' ? [row] : []),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('[data-timeline-notification]').exists()).toBe(false);
    expect(
      wrapper.get('[data-timeline-source="automations"] [role="alert"]').text()
    ).toContain('.ERROR');
  });

  it('clears previously visible notification state immediately on profile changes', async () => {
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(
          source,
          source === 'automations' ? [deliveredAutomation()] : []
        ),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('[data-timeline-notification]').exists()).toBe(true);
    API.page.mockReturnValue(new Promise(() => {}));
    await wrapper.setProps({ authorityKey: 'changed-profile' });
    expect(wrapper.find('[data-timeline-notification]').exists()).toBe(false);
  });

  it('uses the native task status label and keeps technical identifiers in collapsed details', async () => {
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-timeline-current-status]').text()).toBe(
      'Em andamento'
    );
    const details = wrapper.get('[data-timeline-details]');
    expect(details.attributes('open')).toBeUndefined();
    expect(details.text()).toContain('projects.task.created');
    expect(details.text()).toContain('SYNTHETIC-request-1');
  });

  it('preserves an account-defined Service Desk status instead of translating it as a task enum', async () => {
    const ticket = event(3, {
      id: 'ticket:3',
      event_type: 'ticket_event',
      native_event: 'updated',
      target: { kind: 'service_desk_ticket', id: '101' },
    });
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(source, source === 'tickets' ? [ticket] : []),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-timeline-current-status]').text()).toBe(
      'in_progress'
    );
  });

  it('consolidates actual events in time order and reads current task owner/deadline without writes', async () => {
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(
          source,
          { reviews: [review()], tasks: [event(1)] }[source] || []
        ),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(API.page).toHaveBeenCalledTimes(timelineSources.length);
    expect(
      wrapper
        .findAll('[data-timeline-event]')
        .map(row => row.attributes('data-timeline-event'))
    ).toEqual(['review:2', 'task:1']);
    expect(wrapper.text()).toContain('SYNTHETIC current owner');
    expect(wrapper.text()).toContain('02/12/2026');
    expect(wrapper.text()).toContain('SYNTHETIC-request-1');
    expect(wrapper.get('[data-timeline-event="task:1"] time').text()).toContain(
      '09:00'
    );
    expect(wrapper.getComponent({ name: 'RouterLink' }).props('to')).toEqual({
      name: 'jrc_projects_detail',
      params: { accountId: '1', projectId: '9' },
      query: { tab: 'board', taskId: '101' },
    });
    expect(wrapper.findAll('form, input, textarea')).toHaveLength(0);
  });

  it('marks the loaded scope and paginates one source without dropping other sources', async () => {
    const pageOne = Array.from({ length: 20 }, (_, i) => event(i + 1));
    API.page.mockImplementation((_account, _record, source, page) =>
      Promise.resolve({
        data:
          source === 'tasks'
            ? body(source, page === 1 ? pageOne : [event(21)], page, 21)
            : body(source, source === 'reviews' ? [review()] : []),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-timeline-coverage]').text()).toContain(
      '.PARTIAL'
    );
    const taskSource = wrapper.get('[data-timeline-source="tasks"]');
    expect(taskSource.text()).toContain('"total":21');
    expect(wrapper.findAll('[data-timeline-event]')).toHaveLength(21);
    await taskSource.get('[data-timeline-next]').trigger('click');
    await flushPromises();
    expect(wrapper.findAll('[data-timeline-event]')).toHaveLength(2);
    expect(wrapper.find('[data-timeline-event="review:2"]').exists()).toBe(
      true
    );
    expect(wrapper.find('[data-timeline-event="task:21"]').exists()).toBe(true);
    expect(API.page).toHaveBeenLastCalledWith(
      '1',
      '5',
      'tasks',
      2,
      expect.any(Object)
    );
    await taskSource.get('[data-timeline-previous]').trigger('click');
    await flushPromises();
    expect(wrapper.findAll('[data-timeline-event]')).toHaveLength(21);
  });

  it.each([401, 403, 404, 503])(
    'keeps source failure %s explicit while authorized sources remain available',
    async status => {
      API.page.mockImplementation((_account, _record, source) =>
        source === 'tickets'
          ? Promise.reject(
              Object.assign(new Error('Source unavailable'), {
                response: { status },
              })
            )
          : Promise.resolve({
              data: body(source, source === 'tasks' ? [event(1)] : []),
            })
      );
      const wrapper = render();
      await flushPromises();
      expect(wrapper.find('[data-timeline-event="task:1"]').exists()).toBe(
        true
      );
      const source = wrapper.get('[data-timeline-source="tickets"]');
      expect(source.get('[role="alert"]').text()).toContain(
        status === 503 ? '.ERROR' : '.DENIED'
      );
      expect(source.find('[data-timeline-source-page]').exists()).toBe(false);
      API.page.mockResolvedValueOnce({ data: body('tickets') });
      await source.get('[data-timeline-retry]').trigger('click');
      await flushPromises();
      expect(source.find('[role="alert"]').exists()).toBe(false);
    }
  );

  it('removes prior current state immediately when refresh later reports revoked access', async () => {
    const wrapper = render();
    await flushPromises();
    API.page.mockRejectedValue({ response: { status: 403 } });
    await wrapper.get('[data-timeline-refresh]').trigger('click');
    expect(wrapper.find('[data-timeline-current]').exists()).toBe(false);
    await flushPromises();
    expect(wrapper.find('[data-timeline-open]').exists()).toBe(false);
    expect(wrapper.findAll('[role="alert"]')).toHaveLength(7);
    expect(wrapper.find('[data-timeline-empty]').exists()).toBe(false);
  });

  it('aborts all old requests and rejects delayed responses on account/recording/profile changes', async () => {
    let finish;
    API.page.mockImplementation((_account, _record, source) =>
      source === 'tasks'
        ? new Promise(resolve => {
            finish = resolve;
          })
        : Promise.resolve({ data: body(source) })
    );
    const wrapper = render();
    const oldSignal = API.page.mock.calls.find(call => call[2] === 'tasks')[4]
      .signal;
    await wrapper.setProps({ authorityKey: 'revoked-profile' });
    expect(oldSignal.aborted).toBe(true);
    finish({ data: body('tasks', [event(1)]) });
    await flushPromises();
    expect(wrapper.find('[data-timeline-event]').exists()).toBe(false);
    expect(API.page).toHaveBeenCalledTimes(7);
  });

  it.each([
    { account_id: '999' },
    { recording_id: '999' },
    { call_session_id: '999' },
    { call_id: 'SYNTHETIC-other-call' },
    { source: 'tickets' },
    { timezone: 'Invalid/Timezone' },
    { meta: { page: 1, per_page: 20, total: 21, pages: 2 } },
  ])('rejects a mismatched or incomplete native response %j', async changes => {
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data:
          source === 'tasks'
            ? { ...body(source, [event(1)]), ...changes }
            : body(source),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('[data-timeline-event]').exists()).toBe(false);
    expect(
      wrapper.get('[data-timeline-source="tasks"] [role="alert"]').text()
    ).toContain('.ERROR');
  });

  it('states the latest-analysis limit and preserves missing authorship/date/correlation', async () => {
    API.page.mockImplementation((_account, _record, source) =>
      Promise.resolve({
        data: body(
          source,
          source === 'analysis'
            ? [
                event(1, {
                  id: 'analysis:abcd',
                  event_type: 'analysis',
                  native_event: 'analysis',
                  occurred_at: null,
                  actor: { kind: 'unknown', id: null, name: null },
                  correlation_id: null,
                  target: null,
                  current: null,
                }),
              ]
            : []
        ),
      })
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-timeline-source="analysis"]').text()).toContain(
      '.LATEST'
    );
    expect(wrapper.text()).toContain('.NO_DATE');
    expect(wrapper.text()).toContain('.UNKNOWN_ACTOR');
    expect(wrapper.text()).toContain('.NO_CORRELATION');
  });

  it('refreshes native reads after confirmed source changes and aborts on unmount', async () => {
    const wrapper = render();
    await flushPromises();
    await wrapper.setProps({ revision: 1 });
    await flushPromises();
    expect(API.page).toHaveBeenCalledTimes(14);
    API.page.mockReturnValue(new Promise(() => {}));
    await wrapper.get('[data-timeline-refresh]').trigger('click');
    const signal = API.page.mock.lastCall[4].signal;
    wrapper.unmount();
    expect(signal.aborted).toBe(true);
  });
});
