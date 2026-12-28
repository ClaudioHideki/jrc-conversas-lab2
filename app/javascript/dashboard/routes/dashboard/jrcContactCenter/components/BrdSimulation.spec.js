import { mount } from '@vue/test-utils';
import { describe, it, expect } from 'vitest';
import BrdSimulation from './BrdSimulation.vue';

const menus = [
  {
    id: '1',
    name: 'Menu A',
    options: [
      { key: '1', redirect: 'U', id: '2' },
      { key: '2', redirect: 'Q', id: '9' },
    ],
  },
  {
    id: '2',
    name: 'Menu B',
    options: [
      { key: '1', redirect: 'U', id: '1' },
      { key: '2', redirect: 'R', id: '9' },
    ],
  },
];
const routing = [
  { resource: 'numbers', id: '3', name: 'DID A', redirect: 'U', target: '1' },
  { resource: 'numbers', id: '4', name: 'DID B', redirect: 'T', target: '1' },
  { resource: 'extensions', id: '9', name: '101' },
];
describe('Scoped local simulation', () => {
  it('follows the selected DID, warns on a cycle, and resolves a unique destination', async () => {
    const wrapper = mount(BrdSimulation, { props: { menus, routing } });
    await wrapper.get('select').setValue('0');
    await wrapper.get('[data-sim-key="1"]').trigger('click');
    await wrapper.get('[data-sim-key="1"]').trigger('click');
    expect(wrapper.get('[role=alert]').text()).toContain('Ciclo');
    await wrapper.get('[data-sim-key="2"]').trigger('click');
    expect(wrapper.get('ol').text()).toContain('101');
    expect(wrapper.find('[role=alert]').exists()).toBe(false);
  });
  it('returns to an earlier menu and resets when the source changes', async () => {
    const wrapper = mount(BrdSimulation, { props: { menus, routing } });
    await wrapper.get('select').setValue('2');
    await wrapper.get('[data-sim-key="1"]').trigger('click');
    await wrapper.get('ol button').trigger('click');
    expect(wrapper.get('ol').text()).not.toContain('Menu B');
    await wrapper.setProps({ routing: [] });
    expect(wrapper.get('ol').text()).toBe('');
  });
  it('never guesses T or resolves a queue by extension ID', async () => {
    const wrapper = mount(BrdSimulation, { props: { menus, routing } });
    await wrapper.get('select').setValue('1');
    expect(wrapper.get('[role=alert]').text()).toContain('indisponível');
    await wrapper.get('select').setValue('2');
    await wrapper.get('[data-sim-key="2"]').trigger('click');
    expect(wrapper.get('[role=alert]').text()).toContain('indisponível');
    expect(wrapper.get('ol').text()).not.toContain('101');
  });
});
