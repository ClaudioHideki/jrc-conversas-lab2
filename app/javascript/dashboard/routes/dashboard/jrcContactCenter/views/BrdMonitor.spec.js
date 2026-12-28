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
        queues: [
          {
            id: 5,
            name: '81',
            number: '6001',
            members: [
              {
                name: 'Agente de Teste',
                extension: '1100',
                state: 'available',
              },
            ],
          },
          { id: 6, name: '82', number: '6008', members: null },
        ],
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
    await view
      .findAll('button')
      .find(b => b.text() === 'Filas')
      .trigger('click');
    const query = view.get('[data-queue-search]');
    await query.setValue('de teste');
    expect(view.get('summary').text()).toContain('1 participante');
    await query.setValue('6008');
    expect(view.find('summary').exists()).toBe(false);
    expect(view.text()).toContain('82');
    await query.setValue('999999');
    expect(view.text()).toContain('Nenhuma fila corresponde');
    await view
      .findAll('button')
      .find(b => b.text() === 'Visão geral')
      .trigger('click');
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
