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
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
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

describe('Card sync entry points', () => {

 it('labels only the six direct cards, without requiring publication',async()=>{
   const res=response([...allowed,...restricted])
   res.data.capabilities={configuration_global:true,administer:true,publish:false}
   API.administration.mockResolvedValueOnce(res)
   const wrapper=render()
   await flushPromises()
   expect(wrapper.findAll('[data-card-sync]').map(el=>el.element.closest('[data-card]').dataset.card).sort()).toEqual(['audio','extensions','hours','ivr','numbers','queues'])
 })
 it('keeps sync hidden for restricted scope',async()=>{
   const res=response([...allowed,...restricted])
   res.data.capabilities={configuration_global:false,administer:true,publish:true}
   API.administration.mockResolvedValueOnce(res)
   const wrapper=render()
   await flushPromises()
   expect(wrapper.findAll('[data-card-sync]')).toHaveLength(0)
 })

});
