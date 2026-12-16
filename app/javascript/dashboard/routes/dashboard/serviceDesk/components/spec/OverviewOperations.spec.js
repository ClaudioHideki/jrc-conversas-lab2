import { afterEach, describe, expect, it } from 'vitest';
import { mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import messages from 'dashboard/i18n/locale/pt_BR/jrcServiceDesk.json';
import Overview from '../OverviewOperations.vue';
let wrapper;
afterEach(() => wrapper?.unmount());
const data = {
  sla: {
    running_breached: 2,
  },
  evolution: [
    { date: '2026-10-01', count: 3, resolved: 0 },
    { date: '2026-10-10', count: 4, resolved: 1 },
    { date: '2026-10-11', count: 2, resolved: 2 },
  ],
  top_categories: [{ id: '12', name: 'Telefonia', count: 3 }],
  top_customers: [{ id: '22', name: 'Empresa de teste', count: 2 }],
  by_agent: [
    {
      id: '900',
      account_user_id: '70',
      unit_id: '10',
      name: 'Operador',
      count: 4,
      finished: 2,
    },
  ],
};
const render = (props = {}) => {
  wrapper = mount(Overview, {
    props: { data, ...props },
    global: {
      plugins: [
        createI18n({
          legacy: false,
          locale: 'pt_BR',
          messages: { pt_BR: messages },
        }),
      ],
      stubs: {
        Panel: {
          props: ['title'],
          template:
            '<section><h2>{{ title }}</h2><slot name="actions" /><slot /></section>',
        },
      },
    },
  });
};
describe('Overview uses measured backend data', () => {
  it('renders one dashboard grid with a two-series trend and the three operational panels', () => {
    render();
    const titles = wrapper.findAll('h2').map(heading => heading.text());
    expect(titles).toEqual([
      'Evolução dos chamados',
      'Principais categorias',
      'Chamados por responsável',
      'Clientes com mais chamados',
      'Atenção necessária',
    ]);
    expect(wrapper.findAll('svg')).toHaveLength(1);
    expect(wrapper.findAll('polyline')).toHaveLength(2);
    expect(
      wrapper
        .get('tbody tr')
        .findAll('td')
        .map(cell => cell.text())
    ).toEqual(['4', '2']);
  });

  it('uses the received counts to plot the category and customer bars', () => {
    render();
    const bars = wrapper.findAll('progress').map(bar => bar.attributes());
    expect(bars).toMatchObject([
      { 'aria-label': 'Telefonia', value: '3', max: '3' },
      { 'aria-label': 'Empresa de teste', value: '2', max: '2' },
    ]);
  });

  it('uses AccountUser and unit for assignee drilldown rather than membership identity', async () => {
    render({ canViewTickets: true });
    await wrapper.get('tbody button').trigger('click');
    expect(wrapper.emitted('navigate')[0][0]).toMatchObject({
      name: 'tickets',
      query: { assignee_id: '70', unit_id: '10', phase: 'active' },
    });
  });

  it('retains date gaps and displays a dash when SLA measurements are missing', () => {
    render({ data: { ...data, sla: null } });
    const circles = wrapper.findAll('circle');
    expect(Number(circles[1].attributes('cx'))).toBeGreaterThan(400);
    const attention = wrapper.findAll('section').at(-1);
    expect(attention.get('strong').text()).toBe('—');
    expect(attention.find('button').exists()).toBe(false);
  });

  it('opens both attention lists without navigating away', async () => {
    render({ canViewTickets: true, canViewSla: true });
    const buttons = wrapper.findAll('section').at(-1).findAll('button');
    await buttons[0].trigger('click');
    await buttons[1].trigger('click');
    expect(wrapper.emitted('attention')).toEqual([
      ['breached'],
      ['unassigned'],
    ]);
    expect(wrapper.emitted('navigate')).toBeUndefined();
  });
});
