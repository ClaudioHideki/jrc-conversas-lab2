import { mount, flushPromises } from '@vue/test-utils';
import { it, expect, vi } from 'vitest';
import PabxMonitorPage from './PabxMonitorPage.vue';
import API from 'dashboard/api/jrcContactCenter';

vi.mock('vue-router', () => ({
  useRoute: () => ({ params: { accountId: 1 } }),
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => ({ value: { id: 1, accounts: [{ id: 1 }] } }),
}));
vi.mock('dashboard/helper/accountMembershipAccess', () => ({
  accountMembershipAccess: () => true,
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { pabxMonitor: vi.fn() },
}));
vi.mock('../../webphone/CallHistoryPanel.vue', () => ({
  default: { template: '<div />' },
}));

it('filters, pages and masks unavailable observations instead of counting an outage as zero', async () => {
  vi.useFakeTimers();
  const agents = Array.from({ length: 40 }, (_, i) => ({
    id: i + 1,
    extension: String(1000 + i),
    technical: String(81000 + i),
    name: 'Agent ' + (i + 1),
    teams: ['A'],
    queues: ['81'],
    links: i ? 1 : 2,
    state: 'available',
  }));
  API.pabxMonitor
    .mockResolvedValueOnce({
      data: {
        account_id: 1,
        status: 'ok',
        observed_at: new Date().toISOString(),
        agents,
        queues: [],
        additional: 8,
      },
    })
    .mockRejectedValueOnce(new Error('offline'));
  const view = mount(PabxMonitorPage, {
    global: { stubs: { RouterLink: true } },
  });
  try {
    await flushPromises();
    expect(view.findAll('tbody tr')).toHaveLength(8);
    expect(view.text()).toContain('Ramal compartilhado');
    await view.get('input[type=search]').setValue('81012');
    expect(view.findAll('tbody tr')).toHaveLength(1);
    expect(view.text()).toContain('Agent 13');
    await vi.advanceTimersByTimeAsync(10000);
    await flushPromises();
    expect(view.text()).toContain('Falha de comunicação');
    expect(view.text()).not.toContain('Agent 13');
    expect(view.text()).not.toContain('Cadastrados');
  } finally {
    view.unmount();
    vi.useRealTimers();
  }
});
