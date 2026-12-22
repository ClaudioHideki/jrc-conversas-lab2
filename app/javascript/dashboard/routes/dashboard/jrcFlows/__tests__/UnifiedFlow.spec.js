import { mount } from '@vue/test-utils';
import { ref, nextTick } from 'vue';
import { createStore } from 'vuex';
import { useAccount } from 'dashboard/composables/useAccount';
import FlowsWorkspace from '../FlowsWorkspace.vue';

vi.mock('dashboard/composables/useAccount', () => ({ useAccount: vi.fn() }));
vi.mock('../NativeFlowModule.vue', () => ({
  default: { template: '<div data-native />' },
}));
vi.mock('../FlowsPage.vue', () => ({
  default: { template: '<div data-local />' },
}));
vi.mock('../AgentFlowsPage.vue', () => ({
  default: { template: '<div data-agent />' },
}));
vi.mock('../../jrcContactCenter/views/IvrDraftsPage.vue', () => ({
  default: { template: '<div data-ivr />' },
}));

const permissions = ['jrc_contact_center_view', 'jrc_contact_center_configure'];
let view;
let id;
let store;
beforeEach(() => {
  id = ref(1);
  useAccount.mockReturnValue({
    accountId: id,
    currentAccount: ref({
      features: { jrc_flows: true, jrc_broker: true, jrc_contact_center: true },
    }),
    accountScopedRoute: (name, params) => ({ name, params }),
  });
  window.chatwootConfig = { jrcFlowsEnabled: true, jrcBrokerEnabled: true };
  store = createStore({
    state: () => ({ role: 'administrator', permissions }),
    getters: {
      getCurrentUser: s => ({
        id: 5,
        accounts: [{ id: 1, permissions: s.permissions }],
      }),
      getCurrentRole: s => s.role,
      getCurrentCustomRoleId: () => null,
    },
  });
  view = mount(FlowsWorkspace, {
    global: { plugins: [store], stubs: { RouterLink: true } },
  });
});
afterEach(() => {
  view.unmount();
  delete window.chatwootConfig;
});
it('keeps the embedded Broker session mounted across local and voice workspaces', async () => {
  await view.get('[data-flow-area="broker"]').trigger('click');
  const native = view.get('[data-native]').element;
  await view.get('[data-flow-area="voice"]').trigger('click');
  expect(view.get('[data-ivr]').isVisible()).toBe(true);
  expect(view.get('[data-native]').isVisible()).toBe(false);
  await view.get('[data-flow-area="local"]').trigger('click');
  expect(view.get('[data-local]').isVisible()).toBe(true);
  expect(view.get('[data-native]').element).toBe(native);
});
it('drops previous account state and does not offer voice to another account', async () => {
  await view.get('[data-flow-area="voice"]').trigger('click');
  id.value = 2;
  await nextTick();
  expect(view.find('[data-ivr]').exists()).toBe(false);
  expect(view.find('[data-flow-area="voice"]').exists()).toBe(false);
});
it('revokes voice and editor access on permission changes', async () => {
  await view.get('[data-flow-area="voice"]').trigger('click');
  store.state.permissions = [];
  store.state.role = 'agent';
  await nextTick();
  expect(view.find('[data-ivr]').exists()).toBe(false);
  expect(view.find('[data-local]').exists()).toBe(false);
  expect(view.get('[data-agent]').isVisible()).toBe(true);
});
