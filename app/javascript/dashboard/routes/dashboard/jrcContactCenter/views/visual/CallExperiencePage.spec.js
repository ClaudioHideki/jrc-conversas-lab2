import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { reactive, ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import CallExperiencePage from './CallExperiencePage.vue';

const mocks = vi.hoisted(() => ({ route: null, actor: null }));
vi.mock('vue-router', () => ({ useRoute: () => mocks.route }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.actor,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { context: vi.fn() },
}));
const render = () =>
  mount(CallExperiencePage, {
    global: {
      stubs: {
        VisualShowcasePage: {
          template: '<p data-reference>REFERENCE ONLY</p>',
        },
        CallWorkspace: {
          name: 'CallWorkspace',
          props: ['callId', 'context'],
          template: '<p data-native-call>{{ callId }}</p>',
        },
      },
    },
  });
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  mocks.route = reactive({ params: { accountId: '1' }, query: {} });
  mocks.actor = ref({
    id: 4,
    type: 'User',
    accounts: [
      { id: 1, role: 'agent', permissions: ['jrc_contact_center_operate'] },
    ],
  });
  API.context.mockResolvedValue({
    data: { account_id: '1', capabilities: { operate: true } },
  });
});

describe('native call versus visual reference', () => {
  it('preserves the identified visual reference when no operational call is selected', async () => {
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('[data-reference]').exists()).toBe(true);
    expect(wrapper.find('[data-native-call]').exists()).toBe(false);
  });
  it('shows only the native workspace for an explicit operational call', async () => {
    mocks.route.params.callId = '7';
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-native-call]').text()).toBe('7');
    expect(wrapper.find('[data-reference]').exists()).toBe(false);
  });
  it('does not substitute a demonstration for a selected call when its context lookup fails', async () => {
    mocks.route.query.callId = '8';
    API.context.mockRejectedValueOnce(
      new Error('SYNTHETIC unavailable context')
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-native-call]').text()).toBe('8');
    expect(wrapper.get('[data-call-context-error]').attributes('role')).toBe(
      'alert'
    );
    expect(wrapper.find('[data-reference]').exists()).toBe(false);
  });
});

it('clears and reauthorizes a selected call after a same-account permission withdrawal', async () => {
  mocks.route.params.callId = '7';
  const wrapper = render();
  await flushPromises();
  const original = wrapper.getComponent({ name: 'CallWorkspace' }).vm;
  let resolveContext;
  API.context.mockImplementationOnce(
    () =>
      new Promise(resolve => {
        resolveContext = resolve;
      })
  );
  mocks.actor.value.accounts[0].permissions = ['jrc_contact_center_view'];
  await flushPromises();
  const fresh = wrapper.getComponent({ name: 'CallWorkspace' });
  expect(fresh.vm).not.toBe(original);
  expect(fresh.props('context')).toBeNull();
  expect(API.context).toHaveBeenCalledTimes(2);
  resolveContext({
    data: { account_id: '1', capabilities: { operate: false } },
  });
  await flushPromises();
  expect(fresh.props('context').capabilities.operate).toBe(false);
});

it('does not let a late old-actor context restore withdrawn authority', async () => {
  mocks.route.params.callId = '7';
  let resolveOld;
  API.context.mockImplementationOnce(
    () =>
      new Promise(resolve => {
        resolveOld = resolve;
      })
  );
  const wrapper = render();
  API.context.mockResolvedValueOnce({
    data: { account_id: '1', capabilities: { operate: false } },
  });
  mocks.actor.value.id = 9;
  await flushPromises();
  resolveOld({ data: { account_id: '1', capabilities: { operate: true } } });
  await flushPromises();
  expect(
    wrapper.getComponent({ name: 'CallWorkspace' }).props('context')
      .capabilities.operate
  ).toBe(false);
  expect(API.context).toHaveBeenCalledTimes(2);
});

it('removes native call data on logout without another context request', async () => {
  mocks.route.params.callId = '7';
  const wrapper = render();
  await flushPromises();
  mocks.actor.value = null;
  await flushPromises();
  expect(wrapper.find('[data-native-call]').exists()).toBe(false);
  expect(wrapper.find('[data-reference]').exists()).toBe(false);
  expect(API.context).toHaveBeenCalledTimes(1);
});

it('rejects a context response from another account without replacing the call with a demo', async () => {
  mocks.route.params.callId = '7';
  API.context.mockResolvedValueOnce({
    data: { account_id: '9', capabilities: { operate: true } },
  });
  const wrapper = render();
  await flushPromises();
  expect(
    wrapper.getComponent({ name: 'CallWorkspace' }).props('context')
  ).toBeNull();
  expect(wrapper.find('[data-reference]').exists()).toBe(false);
});

it('ignores presence-only changes rather than repeatedly resetting a live call', async () => {
  mocks.route.params.callId = '7';
  const wrapper = render();
  await flushPromises();
  const original = wrapper.getComponent({ name: 'CallWorkspace' }).vm;
  mocks.actor.value.availability_status = 'busy';
  await flushPromises();
  expect(API.context).toHaveBeenCalledTimes(1);
  expect(wrapper.getComponent({ name: 'CallWorkspace' }).vm).toBe(original);
});
