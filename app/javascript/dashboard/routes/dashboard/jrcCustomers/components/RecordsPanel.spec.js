import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcCustomers';
import RecordsPanel from './RecordsPanel.vue';

const native = vi.hoisted(() => ({
  accountId: null,
  identity: null,
  date: vi.fn(),
  accountScopedRoute: vi.fn(),
}));
vi.mock('../useCustomerMaster', () => ({ useCustomerMaster: () => native }));
vi.mock('../../crm/composables/useCommercialLabels', () => ({
  useCommercialLabels: () => ({ statusLabel: value => value }),
}));
vi.mock('dashboard/api/jrcCustomers', () => ({
  default: { contactRecords: vi.fn(), records: vi.fn() },
}));
const payload = () => ({
  payload: [
    {
      id: 8,
      title: 'SYNTHETIC authorized record',
      status: 'open',
      created_at: '2026-11-01T08:00:00Z',
      updated_at: '2026-12-02T09:10:00Z',
    },
  ],
  meta: { page: 1, total: 1, per_page: 25 },
});
const render = (props = {}) =>
  mount(RecordsPanel, {
    props: { contactId: '33', kind: 'contracts', ...props },
    global: {
      stubs: { RouterLink: { props: ['to'], template: '<a><slot /></a>' } },
    },
  });
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  native.accountId = ref('1');
  native.identity = ref('SYNTHETIC actor account 1');
  native.date.mockImplementation(value => 'SYNTHETIC native date ' + value);
  native.accountScopedRoute.mockImplementation((name, params, query) => ({
    name,
    params,
    query,
  }));
  API.contactRecords.mockResolvedValue({ data: payload() });
});

describe('optional native record source metadata (transport fixtures, not native API authority proof)', () => {
  it('preserves the existing view by default and does not perform extra reads when metadata is enabled', async () => {
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).toContain(
      'open / SYNTHETIC native date 2026-11-01T08:00:00Z'
    );
    expect(wrapper.find('[data-native-record-updated]').exists()).toBe(false);
    await wrapper.setProps({ showSourceMetadata: true });
    expect(wrapper.get('[data-native-record-source]').text()).toContain('CRM');
    expect(API.contactRecords).toHaveBeenCalledTimes(1);
  });
  it('presents the exact source update separately from the original creation time and status', async () => {
    const wrapper = render({ showSourceMetadata: true });
    await flushPromises();
    const updated = wrapper.get('[data-native-record-updated] time');
    expect(updated.attributes('datetime')).toBe('2026-12-02T09:10:00Z');
    expect(updated.text()).toBe('SYNTHETIC native date 2026-12-02T09:10:00Z');
    expect(wrapper.text()).toContain('2026-11-01T08:00:00Z');
    expect(wrapper.text()).toContain('open');
    expect(native.date).toHaveBeenCalledWith('2026-12-02T09:10:00Z');
  });
  it.each([null, 'SYNTHETIC invalid date'])(
    'keeps missing or invalid source update %s unknown without substituting creation time',
    async updatedAt => {
      const data = payload();
      data.payload[0].updated_at = updatedAt;
      API.contactRecords.mockResolvedValueOnce({ data });
      const wrapper = render({ showSourceMetadata: true });
      await flushPromises();
      expect(wrapper.get('[data-native-record-updated]').text()).toContain(
        'Não informado pela origem'
      );
      expect(wrapper.find('[data-native-record-updated] time').exists()).toBe(
        false
      );
      expect(wrapper.get('[data-native-record-updated]').text()).not.toContain(
        '2026-11-01'
      );
    }
  );
  it('uses the selected native module and never infers a source from record text', async () => {
    const data = payload();
    data.payload[0].title = 'SYNTHETIC CRM-looking title';
    API.contactRecords.mockResolvedValue({ data });
    const wrapper = render({ kind: 'tickets', showSourceMetadata: true });
    await flushPromises();
    expect(wrapper.get('[data-native-record-source]').text()).toContain(
      'Service Desk'
    );
    expect(wrapper.get('[data-native-record-source]').text()).not.toContain(
      'CRM'
    );
    await wrapper.setProps({ kind: 'projects' });
    await flushPromises();
    expect(wrapper.get('[data-native-record-source]').text()).toContain(
      'Projetos'
    );
  });
  it('does not restore old source dates after the active account changes and its late response resolves', async () => {
    let resolveOld;
    API.contactRecords.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveOld = resolve;
        })
    );
    API.contactRecords.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = render({ showSourceMetadata: true });
    native.accountId.value = '2';
    native.identity.value = 'SYNTHETIC different actor account 2';
    await flushPromises();
    resolveOld({ data: payload() });
    await flushPromises();
    expect(wrapper.find('[data-native-record-updated]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('SYNTHETIC authorized record');
    expect(wrapper.text()).not.toContain('2026-12-02');
  });
});
