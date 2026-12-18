import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, nextTick, reactive } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createStore } from 'vuex';
import JrcContactCenterAPI from 'dashboard/api/jrcContactCenter';
import ContactCenterLayout from './ContactCenterLayout.vue';

const mocks = vi.hoisted(() => ({ route: null, store: null }));
vi.mock('vue-router', () => ({ useRoute: () => mocks.route }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { context: vi.fn() },
}));

const AccountView = defineComponent({
  setup: () => ({ initialAccount: mocks.route.params.accountId }),
  template: '<div data-testid="account-view">{{ initialAccount }}</div>',
});

enableAutoUnmount(afterEach);

describe('Contact Center account navigation', () => {
  beforeEach(() => {
    mocks.route = reactive({ params: { accountId: '1' } });
    mocks.store = createStore({
      state: () => ({
        actor: {
          id: 4,
          type: 'User',
          accounts: [1, 2].map(id => ({
            id,
            role: 'agent',
            permissions: ['jrc_contact_center_view'],
          })),
        },
      }),
      getters: { getCurrentUser: state => state.actor },
    });
    JrcContactCenterAPI.context.mockResolvedValue({
      data: { capabilities: {} },
    });
  });

  it('opens just the desk for a new account administrator without loading operational context', async () => {
    mocks.route.name = 'jrc_contact_center_control_desk';
    mocks.store.state.actor.accounts[0] = {
      id: 1,
      role: 'administrator',
      permissions: ['jrc_control_desk_navigation'],
    };
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: { RouterLink: true, RouterView: AccountView },
      },
    });
    await flushPromises();
    expect(wrapper.get('[data-testid="account-view"]').text()).toBe('1');
    expect(wrapper.findAll('router-link-stub')).toHaveLength(1);
    expect(JrcContactCenterAPI.context).not.toHaveBeenCalled();
    mocks.route.name = 'jrc_contact_center_cockpit';
    await flushPromises();
    expect(wrapper.find('[data-testid="account-view"]').exists()).toBe(false);
  });

  it('discards the previous account view state when switching accounts', async () => {
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: { RouterLink: true, RouterView: AccountView },
      },
    });
    await flushPromises();
    expect(wrapper.get('[data-testid="account-view"]').text()).toBe('1');
    mocks.route.params.accountId = '2';
    await flushPromises();
    expect(wrapper.get('[data-testid="account-view"]').text()).toBe('2');
  });

  it('does not restore privileged navigation from an old account response', async () => {
    let resolveFirst;
    JrcContactCenterAPI.context.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolveFirst = resolve;
        })
    );
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: { RouterLink: true, RouterView: true },
      },
    });
    mocks.route.params.accountId = '2';
    await flushPromises();
    resolveFirst({ data: { capabilities: { supervise: true } } });
    await flushPromises();
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.SUPERVISOR');
  });

  it('does not mount the workspace when the account context rejects access', async () => {
    JrcContactCenterAPI.context.mockRejectedValueOnce(
      new Error('access denied')
    );
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: { RouterLink: true, RouterView: AccountView },
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-testid="account-view"]').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.COMMON.ERROR'
    );
  });

  it('discards the old workspace while the next account is still being authorized', async () => {
    let resolveNext;
    JrcContactCenterAPI.context
      .mockResolvedValueOnce({ data: { capabilities: {} } })
      .mockImplementationOnce(
        () =>
          new Promise(resolve => {
            resolveNext = resolve;
          })
      );
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: { RouterLink: true, RouterView: AccountView },
      },
    });
    await flushPromises();
    expect(wrapper.get('[data-testid="account-view"]').text()).toBe('1');
    mocks.route.params.accountId = '2';
    await nextTick();
    expect(wrapper.find('[data-testid="account-view"]').exists()).toBe(false);
    resolveNext({ data: { capabilities: {} } });
    await flushPromises();
    expect(wrapper.get('[data-testid="account-view"]').text()).toBe('2');
  });
  it('separates authorized navigation and keeps occurrences in CRM', async () => {
    JrcContactCenterAPI.context.mockResolvedValue({
      data: {
        capabilities: { supervise: true, configure: true, reports: true },
      },
    });
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: { RouterLink: true, RouterView: true },
      },
    });
    await flushPromises();
    ['AGENT', 'SUPERVISOR', 'CONTROL_DESK', 'MONITORING', 'SETTINGS'].forEach(
      group => {
        expect(wrapper.text()).toContain(
          `JRC_CONTACT_CENTER.NAV_GROUPS.${group}`
        );
      }
    );
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.OCCURRENCES');
  });

  it('keeps ordinary agent navigation limited to the four attendance pages', async () => {
    mocks.store.state.actor.accounts[0].permissions.push(
      'jrc_contact_center_operate'
    );
    JrcContactCenterAPI.context.mockResolvedValue({
      data: { capabilities: { operate: true } },
    });
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: {
          RouterLink: {
            props: ['to'],
            template: '<a :data-route="to.name"><slot /></a>',
          },
          RouterView: true,
        },
      },
    });
    await flushPromises();
    const links = wrapper.findAll('[data-route]');
    expect(links).toHaveLength(4);
    expect(links.map(link => link.attributes('data-route'))).toEqual([
      'jrc_contact_center_cockpit',
      'jrc_contact_center_call',
      'jrc_contact_center_after_call',
      'jrc_contact_center_customer_360',
    ]);
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.NAV_GROUPS.AGENT');
    expect(wrapper.text()).not.toContain(
      'JRC_CONTACT_CENTER.NAV_GROUPS.SUPERVISOR'
    );
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.NAV.AFTER_CALL');
    const contextReads = JrcContactCenterAPI.context.mock.calls.length;
    JrcContactCenterAPI.context.mockResolvedValue({
      data: { capabilities: { operate: false } },
    });
    mocks.store.state.actor.accounts[0].permissions = [
      'jrc_contact_center_view',
    ];
    await flushPromises();
    expect(JrcContactCenterAPI.context.mock.calls).toHaveLength(
      contextReads + 1
    );
    expect(wrapper.findAll('[data-route]')).toHaveLength(3);
    expect(
      wrapper.findAll('[data-route]').map(link => link.attributes('data-route'))
    ).toEqual([
      'jrc_contact_center_cockpit',
      'jrc_contact_center_call',
      'jrc_contact_center_customer_360',
    ]);
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.AFTER_CALL');
  });
  it('does not replace explicit report/recording denial with configuration or supervision', async () => {
    JrcContactCenterAPI.context.mockResolvedValue({
      data: {
        capabilities: {
          supervise: true,
          configure: true,
          reports: false,
          recordings_view: false,
        },
      },
    });
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: {
          RouterLink: { template: '<a><slot /></a>' },
          RouterView: true,
        },
      },
    });
    await flushPromises();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.NAV.SUPERVISOR');
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.NAV.SETTINGS');
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.REPORTS');
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.RECORDINGS');
  });

  it('does not offer the supervise-only page to a configuration-only user', async () => {
    JrcContactCenterAPI.context.mockResolvedValue({
      data: {
        capabilities: { supervise: false, configure: true, reports: false },
      },
    });
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: {
          RouterLink: { template: '<a><slot /></a>' },
          RouterView: true,
        },
      },
    });
    await flushPromises();
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.SUPERVISOR');
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.NAV.SETTINGS');
  });

  it('offers recording navigation independently from a denied report', async () => {
    JrcContactCenterAPI.context.mockResolvedValue({
      data: { capabilities: { recordings_view: true, reports: false } },
    });
    const wrapper = mount(ContactCenterLayout, {
      global: {
        plugins: [mocks.store],
        stubs: {
          RouterLink: { template: '<a><slot /></a>' },
          RouterView: true,
        },
      },
    });
    await flushPromises();
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.NAV.RECORDINGS');
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.NAV.REPORTS');
  });
});
