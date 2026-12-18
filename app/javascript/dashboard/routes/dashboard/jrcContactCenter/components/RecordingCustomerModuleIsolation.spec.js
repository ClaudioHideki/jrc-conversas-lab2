import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import CustomerAPI from 'dashboard/api/jrcCustomers';
import CallCenterAPI from 'dashboard/api/jrcContactCenter';
import { T } from '../../jrcCustomers/copy';
import RecordingCustomerRecords from './RecordingCustomerRecords.vue';

const native = vi.hoisted(() => ({
  accountId: null,
  identity: null,
  canAccess: null,
}));
vi.mock('../../jrcCustomers/useCustomerMaster', () => ({
  useCustomerMaster: () => ({
    ...native,
    date: value => value,
    accountScopedRoute: (name, params, query) => ({ name, params, query }),
  }),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcCustomers', () => ({
  default: {
    contactOverview: vi.fn(),
    contactRecords: vi.fn(),
    timeline: vi.fn(),
  },
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { call: vi.fn() },
}));
const render = () =>
  mount(RecordingCustomerRecords, {
    props: {
      accountId: '1',
      contactId: '33',
      callSessionId: '15',
      callId: 'SYNTHETIC-call-15',
      enabled: true,
    },
    global: {
      stubs: {
        RouterLink: { props: ['to'], template: '<a><slot /></a>' },
      },
    },
  });
const select = async (wrapper, tab) => {
  await wrapper.get(`[data-customer-records-tab="${tab}"]`).trigger('click');
  await flushPromises();
};
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  native.accountId = ref('1');
  native.identity = ref('SYNTHETIC actor 4 current account 1');
  native.canAccess = ref(true);
  CallCenterAPI.call.mockResolvedValue({
    data: {
      account_id: '1',
      item: {
        id: '15',
        external_session_id: 'SYNTHETIC-call-15',
        contact_id: '33',
        customer: {
          status: 'identified',
          ambiguous: false,
          contacts: [{ id: '33' }],
          directory: { contact_id: '33' },
        },
      },
    },
  });
  CustomerAPI.contactOverview.mockResolvedValue({
    data: {
      capabilities: {
        conversations: true,
        crm: true,
        service_desk: true,
        projects: false,
      },
    },
  });
  CustomerAPI.contactRecords.mockImplementation((id, { kind }) => {
    if (kind === 'tickets')
      return Promise.reject(
        Object.assign(new Error('SYNTHETIC transient source failure'), {
          response: { status: 503 },
        })
      );
    return Promise.resolve({
      data: {
        payload: [{ id: 1, title: `SYNTHETIC authorized ${kind}` }],
        meta: { total: 1, page: 1, per_page: 25 },
      },
    });
  });
  CustomerAPI.timeline.mockResolvedValue({
    data: {
      payload: [
        {
          id: 2,
          source: 'audit',
          title: 'SYNTHETIC authorized event',
          at: '2026-11-30T10:00:00Z',
        },
      ],
      next_cursor: null,
    },
  });
});

describe('recording customer modules keep native reads independent', () => {
  it('loads only capabilities and keeps CRM and history readable after the ticket source fails', async () => {
    const wrapper = render();
    expect(CustomerAPI.contactRecords).not.toHaveBeenCalled();
    await wrapper.get('[data-load-customer-records]').trigger('click');
    await flushPromises();
    expect(CustomerAPI.contactOverview).toHaveBeenCalledWith(
      '33',
      expect.objectContaining({
        accountId: '1',
        params: { view: 'capabilities' },
      })
    );
    await vi.waitFor(() =>
      expect(wrapper.text()).toContain('SYNTHETIC authorized deals')
    );
    await select(wrapper, 'tickets');
    expect(wrapper.get('[data-native-customer-source]').text()).toContain(
      'CUSTOMER_RECORDS.TICKETS'
    );
    expect(wrapper.get('[role="alert"]').text()).toBe(T.requestFailed);
    expect(wrapper.text()).not.toContain(T.noData);
    await select(wrapper, 'activities');
    expect(wrapper.text()).toContain('SYNTHETIC authorized activities');
    expect(wrapper.find('[role="alert"]').exists()).toBe(false);
    await select(wrapper, 'history');
    await vi.waitFor(() =>
      expect(wrapper.text()).toContain('SYNTHETIC authorized event')
    );
    expect(CustomerAPI.contactOverview).toHaveBeenCalledTimes(1);
    expect(CallCenterAPI.call).toHaveBeenCalledTimes(1);
  });

  it.each([401, 403])(
    'preserves the native %s denial for tickets without replacing it with an empty list or blocking CRM',
    async status => {
      const wrapper = render();
      await wrapper.get('[data-load-customer-records]').trigger('click');
      await flushPromises();
      await vi.waitFor(() =>
        expect(wrapper.text()).toContain('SYNTHETIC authorized deals')
      );
      CustomerAPI.contactRecords.mockRejectedValueOnce({
        response: { status, data: { error: 'SYNTHETIC native access denied' } },
      });
      await select(wrapper, 'tickets');
      expect(wrapper.get('[role="alert"]').text()).toBe(
        'SYNTHETIC native access denied'
      );
      expect(wrapper.text()).not.toContain(T.noData);
      expect(wrapper.text()).not.toContain('SYNTHETIC authorized deals');
      await select(wrapper, 'contracts');
      expect(wrapper.text()).toContain('SYNTHETIC authorized contracts');
      expect(wrapper.find('[role="alert"]').exists()).toBe(false);
      expect(CustomerAPI.contactOverview).toHaveBeenCalledTimes(1);
    }
  );

  it('does not consult a module whose current capability is absent', async () => {
    CustomerAPI.contactOverview.mockResolvedValue({
      data: {
        capabilities: {
          conversations: true,
          crm: true,
          service_desk: false,
          projects: false,
        },
      },
    });
    const wrapper = render();
    await wrapper.get('[data-load-customer-records]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-customer-records-tab="tickets"]').exists()).toBe(
      false
    );
    expect(
      CustomerAPI.contactRecords.mock.calls.map(([, params]) => params.kind)
    ).not.toContain('tickets');
    await vi.waitFor(() =>
      expect(wrapper.text()).toContain('SYNTHETIC authorized deals')
    );
  });
});
