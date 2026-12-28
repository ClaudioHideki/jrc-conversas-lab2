import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, reactive, ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import TeamsAPI from 'dashboard/api/teams';
import CustomRoleAPI from 'dashboard/api/customRole';
import AdministrationSection from './AdministrationSection.vue';
import TeamSupervisionEditor from './TeamSupervisionEditor.vue';
import ControlDeskPage from '../views/ControlDeskPage.vue';

const mocks = vi.hoisted(() => ({ route: null, replace: vi.fn(), user: null }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.user,
}));
vi.mock('vue-router', () => ({
  useRoute: () => mocks.route,
  useRouter: () => ({ replace: mocks.replace }),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    administration: vi.fn(),
    pabxEntries: vi.fn(),
    pabxCatalog: vi.fn(),
    publicationOptions: vi.fn(),
    units: vi.fn(),
    queues: vi.fn(),
    queueMemberships: vi.fn(),
    administrativeList: vi.fn(),
    configurationRecord: vi.fn(),
    saveUnit: vi.fn(),
    saveQueue: vi.fn(),
    saveQueueMembership: vi.fn(),
    acwPolicy: vi.fn(),
    updateAcwPolicy: vi.fn(),
  },
}));
vi.mock('dashboard/api/teams', () => ({
  default: {
    create: vi.fn(),
    update: vi.fn(),
    getAgents: vi.fn(),
    updateAgents: vi.fn(),
  },
}));
vi.mock('dashboard/api/customRole', () => ({ default: { get: vi.fn() } }));
const Dialog = defineComponent({
  emits: ['confirm'],
  setup(_props, { expose, emit }) {
    const visible = ref(false);
    expose({
      open: () => {
        visible.value = true;
      },
      close: () => {
        visible.value = false;
      },
    });
    return { visible, confirm: () => emit('confirm'), label: 'SAVE' };
  },
  template:
    '<form v-if="visible" data-dialog @submit.prevent="confirm"><slot /><button data-submit type="submit">{{ label }}</button></form>',
});
enableAutoUnmount(afterEach);
const context = {
  capabilities: { configure: true, configuration_global: true },
  units: [{ id: 1, name: 'Authorized' }],
  queues: [],
  corporate: { companies: [], units: [] },
};
const mountSection = (
  key = 'general',
  state = 'available',
  selectedContext = context,
  extraStubs = {}
) =>
  mount(AdministrationSection, {
    props: { accountId: '1', card: { key, state }, context: selectedContext },
    global: {
      stubs: {
        Dialog,
        RouterLink: true,
        EndingScopedRuleEditor: {
          props: ['accountId'],
          emits: ['close'],
          template:
            '<section data-scoped-rule-dialog><span>{{ accountId }}</span><button data-scoped-rule-close @click="$emit(\'close\')">Close</button></section>',
        },
        ...extraStubs,
      },
    },
  });
beforeEach(() => {
  vi.clearAllMocks();
  mocks.route = reactive({ params: { accountId: '1' }, query: {} });
  mocks.user = ref({
    id: 4,
    type: 'User',
    accounts: [{ id: 1, role: 'administrator', permissions: [] }],
  });
  API.units.mockResolvedValue({
    data: { items: [], meta: { page: 1, pages: 0, total: 0 } },
  });
  API.queues.mockResolvedValue({ data: { items: [] } });
  API.saveUnit.mockResolvedValue({ data: {} });
  API.administrativeList.mockResolvedValue({
    data: { items: [], agents: [], can_manage: true },
  });
});

describe('Embedded PABX catalogs', () => {

 const ctx={...context,capabilities:{configure:true,configuration_global:true,administer:true,publish:false}}
 const units=[{id:1,name:'A'},{id:2,name:'B'}]
 const reply=(p={})=>({data:{state:'ok',account_id:1,unit_id:p.unit_id,units,items:p.page?[{id:'21',name:'Synthetic',revision:'rev',status:'new'}]:[],observed_at:'2026-11-06T00:00:00Z',missing:[],pages:1}})
 beforeEach(()=>{
   API.pabxEntries.mockImplementation(async (a,r,p)=>reply(p))
 })
 it.each(['extensions','ivr','numbers','queues'])('mounts only %s and does not consult on entry',async key=>{
   const w=mountSection(key,'available',ctx)
   await flushPromises()
   if(['numbers','ivr'].includes(key)) {
     await w.get('select[data-number-unit],select[data-publish-unit]').setValue('1')
     await flushPromises()
   }
   expect(w.findAll('[data-sync-resource]')).toHaveLength(1)
   expect(w.get('[data-sync-resource]').attributes('data-sync-resource')).toBe(key)
   expect(w.findAll('[data-resource]')).toHaveLength(0)
   expect(API.pabxCatalog).not.toHaveBeenCalled()
   expect(API.pabxEntries.mock.calls.some(a=>a[2].page)).toBe(false)
   expect(API.publicationOptions).not.toHaveBeenCalled()
 })
 it.each(['extensions','ivr','numbers','queues'])('does not show sync for %s outside global scope',async key=>{
   const w=mountSection(key,'available',{...ctx,capabilities:{...ctx.capabilities,configuration_global:false}})
   await flushPromises()
   expect(w.find('[data-pabx-catalog]').exists()).toBe(false)
   expect(API.pabxEntries).not.toHaveBeenCalled()
 })
 it('keeps the shared catalog out of teams and memberships',async()=>{
   const w=mountSection('queues','available',ctx)
   await flushPromises()
   expect(w.find('[data-consult]').exists()).toBe(true)
   for(const tab of ['teams','memberships']){
    mocks.route.query.queues_tab=tab
    await flushPromises()
    expect(w.find('[data-pabx-catalog]').exists()).toBe(false)
   }
 })
 it.each(['extensions','numbers','ivr'])('discards %s results after a unit change',async key=>{
   const w=mountSection(key,'available',ctx)
   await flushPromises()
   const sel='select[data-number-unit],select[data-publish-unit],select[data-sync-unit]'
   await w.get(sel).setValue('1')
   await flushPromises()
   let finish
   API.pabxEntries.mockImplementationOnce(()=>new Promise(resolve=>{finish=resolve}))
   await w.get('[data-review]').trigger('click')
   await w.get(sel).setValue('2')
   await flushPromises()
   finish(reply({unit_id:1,page:1}))
   await flushPromises()
   expect(w.text()).not.toContain('Synthetic')
   expect(w.find('[data-sync]').exists()).toBe(false)
   await w.get('[data-review]').trigger('click')
   await flushPromises()
   expect(w.get('[data-select-page]').exists()).toBe(true)
   expect(API.pabxEntries.mock.calls.at(-1)[2]).toEqual({unit_id:2,page:1})
 })

});
