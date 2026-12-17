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

  it('shows paid and overdue charges along with non-secret VoIP, support and Radius data', () => {
    const wrapper = mount(BemteviOverview, {
      props: {
        connections: [
          {
            unit_id: 1,
            unit: 'Unidade teste',
            reference_date: '2026-12-15',
            link_state: 'linked',
            details: {
              emails: [],
              phones: [],
              addresses: [],
              plans: [],
              paid_bills_synced: true,
              bills: [
                {
                  code: '1',
                  due_on: '2026-12-01',
                  amount_cents: 900,
                  status: 'open',
                  plans: [],
                },
                {
                  code: '2',
                  due_on: '2026-12-15',
                  amount_cents: 100,
                  status: 'open',
                  plans: [],
                },
                {
                  code: '3',
                  due_on: '2026-12-01',
                  amount_cents: 2000,
                  status: 'paid',
                  plans: [],
                },
              ],
              voip_accounts: [{ code: 'VOIP1', domain: 'voice.example.test' }],
              support_records: [{ code: '42', title: 'Chamado teste' }],
              radius_groups: ['Business'],
            },
          },
        ],
      },
    });

    expect(wrapper.text()).toContain('Total em aberto R$ 10,00');
    expect(wrapper.text()).toContain('Vencida');
    expect(wrapper.text()).toContain('Paga');
    expect(wrapper.text()).toContain('VOIP1');
    expect(wrapper.text()).toContain('Chamado teste');
    expect(wrapper.text()).toContain('Business');
  });
});
