import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { reactive, ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import ControlDeskPage from './ControlDeskPage.vue';

const session = vi.hoisted(() => ({ route: null, user: null }));
vi.mock('vue-router', () => ({ useRoute: () => session.route }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => session.user,
}));
vi.mock('vue-i18n', () => ({
  useI18n: () => ({ t: key => key, tm: () => ({}), rt: key => key }),
}));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { administration: vi.fn() },
}));

vi.mock('../components/AdministrationSection.vue', () => ({
  default: { name: 'AdministrationSection', template: '<section />' },
}));
vi.mock('../components/RoutingDraftWorkspace.vue', () => ({ default: {} }));
vi.mock('../components/AdministrationPendingAlerts.vue', () => ({
  default: {},
}));
vi.mock('../components/ConfigurationAuditPage.vue', () => ({ default: {} }));
vi.mock('../components/RecentConfigurationActivity.vue', () => ({
  default: {},
}));

const allowed = [
  'queues',
  'ivr',
  'hours',
  'audio',
  'pauses',
  'closures',
  'distribution',
  'general',
];
const restricted = [
  'numbers',
  'extensions',
  'permissions',
  'recordings',
  'pabx',
  'approvals',
  'integrations',
];
const response = (keys = allowed, accountId = '1') => ({
  data: {
    account_id: accountId,
    cards: keys.map(key => ({
      key,
      count: key === 'queues' ? 3 : null,
      state: 'available',
    })),
    provider: {},
    capabilities: {},
  },
});
const render = () =>
  mount(ControlDeskPage, {
    global: {
      components: {
        RouterLink: {
          props: { to: { type: Object, required: true } },
          template: '<a :href="to.params.section"><slot /></a>',
        },
      },
      stubs: {
        Icon: true,
        AdministrationPendingAlerts: true,
        AdministrationSection: true,
        ConfigurationAuditPage: true,
        RecentConfigurationActivity: true,
        RoutingDraftWorkspace: true,
      },
    },
  });
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  session.route = reactive({ params: { accountId: '1' }, query: {} });
  session.user = ref({
    id: 10,
    accounts: [
      { id: 1, role: 'administrator' },
      { id: 2, role: 'administrator' },
    ],
  });
  API.administration.mockResolvedValue(response());
});

describe('Control Desk card visibility', () => {
  it('only adds the operator card from an explicit grant and protects direct routes', async () => {
    const { data } = response(['pabx', 'operator']);
    data.desk_sections = ['pabx'];
    data.operator = { units: [], reason: 'IDENTITY' };
    API.administration.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('a[href="operator"]').exists()).toBe(true);
    session.route.params.section = 'operator';
    await flushPromises();
    expect(wrapper.find('[data-operator-desk]').exists()).toBe(true);
    API.administration.mockResolvedValue(response(['pabx'], '2'));
    session.route.params.accountId = '2';
    await flushPromises();
    expect(wrapper.find('[data-operator-desk]').exists()).toBe(false);
  });

  it('opens all fifteen routes without mounting ungranted data controls', async () => {
    const { data } = response();
    data.desk_sections = [...allowed, ...restricted];
    API.administration.mockResolvedValueOnce({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(15);
    expect(wrapper.find('[data-card-restricted]').exists()).toBe(false);
    await restricted.reduce(async (previous, key) => {
      await previous;
      session.route.params.section = key;
      await flushPromises();
      expect(
        wrapper
          .get('[data-section-overview]')
          .attributes('data-section-overview')
      ).toBe(key);
      expect(
        wrapper.find('administration-section-stub, [role=alert]').exists()
      ).toBe(false);
    }, Promise.resolve());
    session.route.params.section = 'queues';
    await flushPromises();
    expect(wrapper.find('administration-section-stub').exists()).toBe(true);
  });

  it('supports a new administrator without granting module data or extra routes', async () => {
    API.administration.mockResolvedValueOnce({
      data: {
        account_id: '1',
        desk_only: true,
        desk_sections: [
          ...allowed,
          ...restricted,
          'audit',
          'events',
          'unknown',
        ],
        cards: [],
        capabilities: {},
      },
    });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(15);
    expect(
      wrapper
        .find(
          '[data-admin-overview-panels], [data-provider-state], [data-card-count-label]'
        )
        .exists()
    ).toBe(false);
    await [...allowed, ...restricted].reduce(async (previous, key) => {
      await previous;
      session.route.params.section = key;
      await flushPromises();
      expect(wrapper.find('[data-section-overview]').exists()).toBe(true);
      expect(
        wrapper
          .find(
            'administration-section-stub, routing-draft-workspace-stub, [role=alert]'
          )
          .exists()
      ).toBe(false);
    }, Promise.resolve());
    await ['audit', 'events', 'unknown'].reduce(async (previous, key) => {
      await previous;
      session.route.params.section = key;
      await flushPromises();
      expect(wrapper.get('[role=alert]').text()).toBe(
        'JRC_CONTACT_CENTER.ADMIN.DENIED'
      );
    }, Promise.resolve());
  });

  it('drops navigation on demotion and ignores it in another account', async () => {
    const { data } = response();
    data.desk_sections = [...allowed, ...restricted];
    API.administration.mockResolvedValue({ data });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(15);
    session.user.value.accounts[0].role = 'agent';
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(8);
    API.administration.mockResolvedValueOnce({
      data: { ...data, account_id: '2' },
    });
    session.route.params.accountId = '2';
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(8);
  });

  it('shows the catalog but links only server-authorized entries', async () => {
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('[data-card]')).toHaveLength(15);
    expect(
      wrapper.findAll('a[data-card]').map(node => node.attributes('href'))
    ).toEqual(allowed);
    expect(wrapper.get('[data-card=queues]').text()).toContain('3');
    expect(wrapper.findAll('[data-card-restricted]')).toHaveLength(7);
    restricted.forEach(key => {
      const node = wrapper.get(`article[data-card="${key}"]`);
      expect(node.attributes('aria-disabled')).toBe('true');
      expect(node.attributes('href')).toBeUndefined();
      expect(
        node.find('a,button,[data-card-count-label],[data-card-state]').exists()
      ).toBe(false);
      expect(node.text()).toContain('JRC_CONTACT_CENTER.ADMIN.DENIED');
    });
    expect(API.administration).toHaveBeenCalledTimes(1);
  });

  it('preserves an authorized card and denies a forced restricted route', async () => {
    const wrapper = render();
    await flushPromises();
    session.route.params.section = 'queues';
    await flushPromises();
    expect(wrapper.find('administration-section-stub').exists()).toBe(true);
    session.route.params.section = 'recordings';
    await flushPromises();
    expect(wrapper.find('administration-section-stub').exists()).toBe(false);
    expect(wrapper.get('[role=alert]').text()).toBe(
      'JRC_CONTACT_CENTER.ADMIN.DENIED'
    );
  });

  it('keeps the current layout and all links for an authorized administrator', async () => {
    API.administration.mockResolvedValueOnce(
      response([...allowed, ...restricted])
    );
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(15);
    expect(wrapper.find('[data-card-restricted]').exists()).toBe(false);
  });

  it('does not borrow an administrator role from a different account', async () => {
    session.user.value.accounts[0].role = 'agent';
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('[data-card]')).toHaveLength(8);
    expect(wrapper.find('[data-card-restricted]').exists()).toBe(false);
  });

  it('keeps the server subset on other accounts and ignores stale responses', async () => {
    let finish;
    API.administration.mockReturnValueOnce(
      new Promise(resolve => {
        finish = resolve;
      })
    );
    const wrapper = render();
    API.administration.mockResolvedValueOnce(response(['hours'], 2));
    session.route.params.accountId = '2';
    await flushPromises();
    finish(response());
    await flushPromises();
    expect(wrapper.findAll('[data-card]')).toHaveLength(1);
    expect(wrapper.get('a[data-card]').attributes('href')).toBe('hours');
  });

  it('drops the catalog on a role change or a failed refresh', async () => {
    const wrapper = render();
    await flushPromises();
    session.user.value.accounts[0].role = 'agent';
    await flushPromises();
    expect(wrapper.findAll('[data-card]')).toHaveLength(8);
    API.administration.mockRejectedValueOnce(new Error('forbidden'));
    session.user.value.accounts[0].role = 'administrator';
    await flushPromises();
    expect(wrapper.find('[data-card]').exists()).toBe(false);
    expect(wrapper.get('[role=alert]').text()).toBe(
      'JRC_CONTACT_CENTER.COMMON.ERROR'
    );
  });

  it('does not render a different account’s data', async () => {
    API.administration.mockResolvedValueOnce(response(allowed, '2'));
    const wrapper = render();
    await flushPromises();
    expect(wrapper.find('[data-card]').exists()).toBe(false);
  });

  it('keeps only the server links when account metadata is absent', async () => {
    const legacy = response();
    delete legacy.data.account_id;
    API.administration.mockResolvedValueOnce(legacy);
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('a[data-card]')).toHaveLength(8);
    expect(wrapper.find('[data-card-restricted]').exists()).toBe(false);
  });

  it('can display fifteen restricted entries without inventing links or counts', async () => {
    API.administration.mockResolvedValueOnce(response([]));
    const wrapper = render();
    await flushPromises();
    expect(wrapper.findAll('article[data-card]')).toHaveLength(15);
    expect(wrapper.find('a[data-card], [data-card-count-label]').exists()).toBe(
      false
    );
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.ADMIN.NO_CARDS');
  });
});
