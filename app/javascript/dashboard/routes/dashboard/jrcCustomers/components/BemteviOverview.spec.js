import { mount } from '@vue/test-utils';
import BemteviOverview from './BemteviOverview.vue';

describe('BemteviOverview', () => {
  it('shows last valid data with an error and distinguishes confirmed empty plans and bills', () => {
    const wrapper = mount(BemteviOverview, {
      props: {
        connections: [
          {
            unit_id: 1,
            unit: 'Unidade teste',
            synced_at: '2026-12-15T12:00:00Z',
            sync_state: 'failed',
            stale: true,
            link_state: 'linked',
            customer_code: '42',
            cnpj: '04252011000110',
            details: {
              emails: [],
              phones: [],
              addresses: [],
              plans: [],
              bills: [],
            },
          },
        ],
      },
    });
    expect(wrapper.text()).toContain('última sincronização válida');
    expect(wrapper.text()).toContain('Nenhum vínculo de plano retornado.');
    expect(wrapper.text()).toContain('Nenhuma cobrança aberta.');
  });

  it('shows a failed first sync as unavailable without presenting empty financial data', () => {
    const wrapper = mount(BemteviOverview, {
      props: {
        connections: [
          {
            unit_id: 1,
            unit: 'Unidade teste',
            sync_state: 'failed',
            link_state: 'unavailable',
          },
        ],
      },
    });
    expect(wrapper.text()).toContain('Os dados ainda estão indisponíveis');
    expect(wrapper.text()).not.toContain('Nenhuma cobrança aberta.');
  });
});
