import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import API from 'dashboard/api/jrcContactCenter';
import TeamQueuesAPI from 'dashboard/api/jrcContactCenterTeamQueues';
import TeamQueuePolicies from './TeamQueuePolicies.vue';
import CalendarDetailsFields from './CalendarDetailsFields.vue';
import { newCalendarDefinition } from '../helpers/calendarForm';

const mocks = vi.hoisted(() => ({ user: null, route: null }));
vi.mock('vue-router', () => ({ useRoute: () => mocks.route }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.user,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { queueCalendar: vi.fn() },
}));
vi.mock('dashboard/api/jrcContactCenterTeamQueues', () => ({
  default: { show: vi.fn(), update: vi.fn() },
}));
enableAutoUnmount(afterEach);
const queue = (id = '20') => ({
  id,
  name: `SYNTHETIC linked queue ${id}`,
  unit_id: '10',
  unit_name: 'SYNTHETIC unit',
  strategy: 'round_robin',
  status: 'active',
});
const source = () => ({ data: { item: { id: '4', queues: [queue()] } } });
const calendarSource = (values = {}) => ({
  data: {
    account_id: '1',
    unit_id: '10',
    queue_id: '20',
    binding: null,
    ...values,
  },
});
const fixture = (mode = 'hours') =>
  mount(TeamQueuePolicies, {
    props: { accountId: '1', teamId: '4', mode },
    global: {
      stubs: { RouterLink: { props: ['to'], template: '<a><slot /></a>' } },
    },
  });
beforeEach(() => {
  vi.clearAllMocks();
  mocks.route = {
    query: {
      native_navigation: '1',
      teams_q: 'SYNTHETIC team',
      queues_tab: 'teams',
      queues_page: '7',
      queues_status: 'inactive',
    },
  };
  mocks.user = ref({
    id: 8,
    accounts: [{ id: 1, role: 'administrator', permissions: [] }],
  });
  TeamQueuesAPI.show.mockResolvedValue(source());
  API.queueCalendar.mockResolvedValue(calendarSource());
});

describe('native team queue policy overview', () => {
  it('shows the linked queue strategy and opens native queue management instead of unrelated inbound routing rules', async () => {
    const wrapper = fixture('distribution');
    await flushPromises();
    expect(TeamQueuesAPI.show).toHaveBeenCalledExactlyOnceWith('1', '4');
    expect(wrapper.findAll('option')).toHaveLength(1);
    expect(wrapper.get('[data-team-queue-strategy]').text()).toBe(
      'JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.ROUND_ROBIN'
    );
    expect(
      wrapper.getComponent('[data-team-policy-manage]').props('to')
    ).toEqual({
      name: 'jrc_contact_center_admin_section',
      params: { accountId: '1', section: 'queues' },
      query: {
        ...mocks.route.query,
        queues_tab: 'queues',
        queues_q: queue().name,
        queues_status: undefined,
        queues_page: 1,
      },
    });
    expect(API.queueCalendar).not.toHaveBeenCalled();
    expect(TeamQueuesAPI.update).not.toHaveBeenCalled();
  });

  it('updates the destination for the selected linked queue without mutating the team return context or granting participation', async () => {
    TeamQueuesAPI.show.mockResolvedValue({
      data: { item: { id: '4', queues: [queue(), queue('21')] } },
    });
    const originalQuery = { ...mocks.route.query };
    const wrapper = fixture('distribution');
    await flushPromises();
    await wrapper.get('[data-team-policy-queue]').setValue('21');
    expect(
      wrapper.getComponent('[data-team-policy-manage]').props('to')
    ).toMatchObject({
      params: { accountId: '1', section: 'queues' },
      query: {
        teams_q: originalQuery.teams_q,
        queues_tab: 'queues',
        queues_q: queue('21').name,
        queues_page: 1,
      },
    });
    expect(mocks.route.query).toEqual(originalQuery);
    expect(API.queueCalendar).not.toHaveBeenCalled();
    expect(TeamQueuesAPI.update).not.toHaveBeenCalled();
  });

  it('shows the saved calendar snapshot read-only and distinguishes it from a changed source', async () => {
    const definition = {
      ...newCalendarDefinition('America/Sao_Paulo'),
      name: 'SYNTHETIC saved calendar',
    };
    definition.weekly['1'] = [['08:00', '12:00']];
    API.queueCalendar.mockResolvedValue(
      calendarSource({
        binding: { calendar_snapshot: { definition } },
        calendar_changed: true,
      })
    );
    const wrapper = fixture();
    await flushPromises();
    expect(API.queueCalendar).toHaveBeenCalledExactlyOnceWith('1', '10', '20');
    expect(
      wrapper.getComponent(CalendarDetailsFields).props('modelValue')
    ).toEqual(definition);
    expect(wrapper.getComponent(CalendarDetailsFields).props('disabled')).toBe(
      true
    );
    expect(wrapper.get('[data-team-calendar-changed]').exists()).toBe(true);
    expect(
      wrapper.getComponent('[data-team-policy-manage]').props('to').query
    ).toEqual({ ...mocks.route.query, calendar_unit: '10', calendar_page: 1 });
    expect(TeamQueuesAPI.update).not.toHaveBeenCalled();
  });

  it('distinguishes an unlinked calendar from an unavailable source and supports a fresh read', async () => {
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.find('[data-team-no-calendar]').exists()).toBe(true);
    API.queueCalendar.mockRejectedValueOnce({ response: { status: 503 } });
    await wrapper.get('[data-team-policy-reload]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-team-no-calendar]').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER_TEAMS.LOAD_ERROR'
    );
    expect(TeamQueuesAPI.update).not.toHaveBeenCalled();
  });

  it('does not infer a default queue or calendar for an unlinked team', async () => {
    TeamQueuesAPI.show.mockResolvedValue({
      data: { item: { id: '4', queues: [] } },
    });
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER_TEAMS.EMPTY');
    expect(wrapper.find('[data-team-policy-queue]').exists()).toBe(false);
    expect(API.queueCalendar).not.toHaveBeenCalled();
  });

  it('does not display a calendar returned for a different queue', async () => {
    API.queueCalendar.mockResolvedValue(calendarSource({ queue_id: '99' }));
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.find('[data-team-no-calendar]').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER_TEAMS.LOAD_ERROR'
    );
  });

  it('clears private names and ignores a delayed calendar after authorization changes', async () => {
    let resolve;
    API.queueCalendar.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture();
    await flushPromises();
    TeamQueuesAPI.show.mockRejectedValueOnce({ response: { status: 403 } });
    mocks.user.value = {
      id: 9,
      accounts: [{ id: 1, role: 'agent', permissions: [] }],
    };
    await flushPromises();
    resolve(calendarSource());
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC linked queue');
    expect(wrapper.find('[data-team-no-calendar]').exists()).toBe(false);
    expect(wrapper.emitted('denied')).toHaveLength(1);
    expect(wrapper.find('[data-team-policy-manage]').exists()).toBe(false);
  });

  it('keeps the current queue selection when an older calendar response arrives', async () => {
    TeamQueuesAPI.show.mockResolvedValue({
      data: { item: { id: '4', queues: [queue(), queue('21')] } },
    });
    let resolve;
    API.queueCalendar.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    API.queueCalendar.mockResolvedValueOnce(calendarSource({ queue_id: '21' }));
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-team-policy-queue]').setValue('21');
    await flushPromises();
    resolve(
      calendarSource({
        binding: {
          calendar_snapshot: {
            definition: {
              ...newCalendarDefinition('UTC'),
              name: 'SYNTHETIC old calendar',
            },
          },
        },
      })
    );
    await flushPromises();
    expect(wrapper.find('[data-team-no-calendar]').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('SYNTHETIC old calendar');
    expect(wrapper.get('[data-team-policy-queue]').element.value).toBe('21');
  });
});
