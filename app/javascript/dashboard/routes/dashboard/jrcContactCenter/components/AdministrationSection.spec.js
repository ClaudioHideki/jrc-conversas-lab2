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
    units: vi.fn(),
    queues: vi.fn(),
    queueMemberships: vi.fn(),
    administrativeList: vi.fn(),
    pabxCatalog: vi.fn(),
    pabxMonitor: vi.fn(),
    pabxEntries: vi.fn(),
    syncPabxEntries: vi.fn(),
    importPabxQueue: vi.fn(),
    publicationOptions: vi.fn(),
    pabxPublication: vi.fn(),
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

describe('administrative workflow', () => {
  it.each([
    'numbers',
    'extensions',
    'pabx',
    'integrations',
    'recordings',
    'general',
    'queues',
    'ivr',
    'audio',
    'pauses',
    'hours',
    'distribution',
    'closures',
  ])('loads the scoped %s list without privileged mutations', async key => {
    API.administrativeList.mockResolvedValueOnce({
      data: { items: [{ id: 1, name: 'SYNTHETIC' }] },
    });
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key, state: 'read_only', desk_read: true },
        context: { capabilities: {}, native_links: {} },
      },
      global: { stubs: { Dialog, RouterLink: true } },
    });
    await flushPromises();
    expect(API.administrativeList).toHaveBeenCalledWith(
      '1',
      key,
      expect.any(Object)
    );
    expect(wrapper.find('[data-resource-row]').exists()).toBe(true);
    expect(wrapper.find('[data-create]').exists()).toBe(false);
    expect(wrapper.find('[data-native-recordings-entry]').exists()).toBe(false);
    expect(API.units).not.toHaveBeenCalled();
    expect(API.queues).not.toHaveBeenCalled();
    expect(API.pabxEntries).not.toHaveBeenCalled();
    expect(API.pabxCatalog).not.toHaveBeenCalled();
  });
  it('shows the existing profile matrix for consultation only', async () => {
    CustomRoleAPI.get.mockResolvedValueOnce({
      data: [
        {
          id: 2,
          name: 'SYNTHETIC',
          permissions: [
            'jrc_contact_center_view',
            'jrc_contact_center_approve',
          ],
        },
      ],
    });
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'permissions', state: 'native_module', desk_read: true },
        context: {
          capabilities: {},
          native_links: {
            access_reader: 'account',
            permissions: true,
            role_editor: true,
          },
        },
      },
      global: { stubs: { Dialog, RouterLink: true } },
    });
    await flushPromises();
    await wrapper.get('select').setValue('2');
    expect(wrapper.findAll('[data-role-category]')).toHaveLength(4);
    expect(
      wrapper.get('[data-native-role-matrix] input').element.disabled
    ).toBe(true);
    expect(wrapper.find('[data-edit-native-role]').exists()).toBe(false);
    expect(wrapper.find('[data-new-native-role]').exists()).toBe(false);
  });
  it('keeps the native approval link dependent on current account scope', async () => {
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'approvals', state: 'native_module', desk_read: true },
        context: { capabilities: {}, native_links: { approvals: true } },
      },
      global: { stubs: { Dialog, RouterLink: true } },
    });
    await flushPromises();
    expect(
      wrapper.find('[data-native-contact-center-approvals]').exists()
    ).toBe(true);
    await wrapper.setProps({
      context: { capabilities: {}, native_links: { approvals: false } },
    });
    expect(
      wrapper.find('[data-native-contact-center-approvals]').exists()
    ).toBe(false);
  });

  it('shows the authorized local availability and scoped count meaning without claiming an applied PABX state', async () => {
    API.administration.mockResolvedValueOnce({
      data: {
        cards: [
          {
            key: 'hours',
            state: 'pending_contract',
            local_state: 'available',
            count: null,
          },
          { key: 'closures', state: 'available', local_state: null, count: 0 },
        ],
        capabilities: {},
        provider: { configured: false },
      },
    });
    const wrapper = mount(ControlDeskPage, {
      global: {
        stubs: {
          RouterLink: { template: '<a><slot /></a>' },
          RecentConfigurationActivity: true,
        },
      },
    });
    await flushPromises();
    expect(wrapper.get('[data-card="hours"] [data-card-state]').text()).toBe(
      'JRC_CONTACT_CENTER.ADMIN.STATES.available'
    );
    expect(
      wrapper.get('[data-card="closures"] [data-card-count-label]').text()
    ).toBe('JRC_CONTACT_CENTER.ADMIN.PENDING_ACW_COUNT');
    expect(wrapper.get('[data-provider-state]').text()).toBe(
      'JRC_CONTACT_CENTER.ADMIN.CONNECTION_MISSING'
    );
  });

  it('provides the native recordings route only with its current independent view authority and does not call an unsupported generic list', async () => {
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'recordings', state: 'pending_contract' },
        context,
      },
      global: {
        stubs: {
          Dialog,
          RouterLink: {
            props: { to: { type: [Object, String], required: true } },
            template: '<a :data-route-name="to.name"><slot /></a>',
          },
        },
      },
    });
    await wrapper.setProps({
      card: {
        key: 'recordings',
        state: 'pending_contract',
        local_state: 'read_only',
      },
      context: {
        ...context,
        capabilities: { configure: false, recordings_view: true },
      },
    });
    await flushPromises();
    const link = wrapper.getComponent('[data-native-recordings-entry]');
    expect(link.props('to')).toEqual({
      name: 'jrc_contact_center_recordings',
      params: { accountId: '1' },
      query: {},
    });
    expect(wrapper.find('[data-create]').exists()).toBe(false);
    expect(API.administrativeList).not.toHaveBeenCalled();
    await wrapper.setProps({
      context: { ...context, capabilities: { recordings_view: false } },
    });
    expect(wrapper.find('[data-native-recordings-entry]').exists()).toBe(false);
  });

  it('distinguishes a usable local draft from the still pending provider operation without enabling generic create or publish', async () => {
    const wrapper = mountSection('ivr', 'pending_contract');
    await wrapper.setProps({
      card: { key: 'ivr', state: 'pending_contract', local_state: 'available' },
    });
    await flushPromises();
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.ADMIN.LOCAL_PROVIDER_PENDING'
    );
    expect(wrapper.text()).not.toContain('JRC_CONTACT_CENTER.ADMIN.PENDING');
    expect(wrapper.find('[data-create], [data-publish]').exists()).toBe(false);
    expect(API.administrativeList).not.toHaveBeenCalled();
  });

  it('opens only the scoped rule editor and resets its reviewed context on account changes', async () => {
    const wrapper = mountSection('closures');
    await wrapper.setProps({
      context: {
        ...context,
        capabilities: { configure: true, configuration_global: false },
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-manage-ending-reasons]').exists()).toBe(false);
    expect(wrapper.find('[data-manage-acw-forms]').exists()).toBe(false);
    await wrapper.get('[data-manage-scoped-ending-rules]').trigger('click');
    expect(wrapper.get('[data-scoped-rule-dialog]').text()).toContain('1');
    await wrapper.setProps({ accountId: '2' });
    expect(wrapper.find('[data-scoped-rule-dialog]').exists()).toBe(false);
    await wrapper.get('[data-manage-scoped-ending-rules]').trigger('click');
    expect(wrapper.get('[data-scoped-rule-dialog]').text()).toContain('2');
    await wrapper.get('[data-scoped-rule-close]').trigger('click');
    expect(wrapper.find('[data-scoped-rule-dialog]').exists()).toBe(false);
    expect(API.acwPolicy).not.toHaveBeenCalled();
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
  });

  it('removes an opened scoped editor when native configuration authority is withdrawn', async () => {
    const wrapper = mountSection('closures');
    await wrapper.setProps({
      context: {
        ...context,
        capabilities: { configure: true, configuration_global: false },
      },
    });
    await wrapper.get('[data-manage-scoped-ending-rules]').trigger('click');
    expect(wrapper.find('[data-scoped-rule-dialog]').exists()).toBe(true);
    await wrapper.setProps({
      context: {
        ...context,
        capabilities: { configure: false, configuration_global: false },
      },
    });
    expect(wrapper.find('[data-scoped-rule-dialog]').exists()).toBe(false);
    expect(wrapper.find('[data-manage-scoped-ending-rules]').exists()).toBe(
      false
    );
    expect(API.acwPolicy).not.toHaveBeenCalled();
  });

  it('does not offer a global ACW change to an operator restricted to a unit', async () => {
    const wrapper = mountSection('closures');
    await wrapper.setProps({
      context: {
        ...context,
        capabilities: { configure: true, configuration_global: false },
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-create]').exists()).toBe(false);
    expect(wrapper.text()).toContain(
      'JRC_CONTACT_CENTER.ADMIN.ACW_GLOBAL_DENIED'
    );
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
  });

  it.each([
    ['ineligible_member', 'ENROLLMENT_BLOCKED'],
    ['member_scope_mismatch', 'ENROLLMENT_SCOPE'],
  ])(
    'preserves the queue draft when enrollment is rejected: %s',
    async (code, message) => {
      mocks.route.query = { queues_tab: 'memberships' };
      API.queueMemberships.mockResolvedValue({
        data: {
          items: [],
          agents: [
            { account_user_id: '8', name: 'Pending', eligible: false },
            { account_user_id: '9', name: 'Eligible', eligible: true },
          ],
        },
      });
      API.saveQueueMembership.mockRejectedValueOnce({
        response: { data: { error: code } },
      });
      const wrapper = mountSection('queues');
      await flushPromises();
      await wrapper.get('[data-create]').trigger('click');
      await flushPromises();
      expect(wrapper.get('option[value="8"]').element.disabled).toBe(true);
      await wrapper.get('[name="account_user_id"]').setValue('9');
      await wrapper.get('[data-dialog]').trigger('submit');
      await flushPromises();
      expect(wrapper.get('[role="alert"]').text()).toBe(
        `JRC_CONTACT_CENTER.ACCESS.${message}`
      );
      expect(wrapper.get('[name="account_user_id"]').element.value).toBe('9');
      expect(
        wrapper.get('[name="account_user_id"]').attributes('aria-invalid')
      ).toBe('true');
    }
  );

  it('keeps an unavailable native recipient disabled with an accurate enrollment label', async () => {
    mocks.route.query = { queues_tab: 'memberships' };
    API.queueMemberships.mockResolvedValue({
      data: {
        items: [],
        agents: [
          {
            account_user_id: '8',
            name: 'SYNTHETIC unavailable',
            eligible: false,
          },
        ],
      },
    });
    const wrapper = mountSection('queues');
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    const option = wrapper.get('option[value="8"]');
    expect(option.element.disabled).toBe(true);
    expect(option.text()).toContain(
      'JRC_CONTACT_CENTER.ACCESS.ENROLLMENT_UNAVAILABLE'
    );
    expect(API.saveQueueMembership).not.toHaveBeenCalled();
  });

  it('does not load a native role editor without the server capability', async () => {
    const wrapper = mountSection('permissions', 'native_module');
    await flushPromises();
    expect(CustomRoleAPI.get).not.toHaveBeenCalled();
    expect(wrapper.find('[data-edit-native-role]').exists()).toBe(false);
  });

  it('loads authorized native profiles and keeps role load failures visible', async () => {
    CustomRoleAPI.get.mockRejectedValueOnce(new Error('Unavailable'));
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'permissions', state: 'native_module' },
        context: {
          ...context,
          native_links: { permissions: true, role_editor: true },
        },
      },
      global: { stubs: { Dialog, RouterLink: true } },
    });
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.COMMON.ERROR'
    );
    expect(wrapper.find('[data-edit-native-role]').exists()).toBe(false);
  });

  it('does not close the native role editor when its form submit bubbles through the dialog', async () => {
    CustomRoleAPI.get.mockResolvedValue({
      data: [
        {
          id: 9,
          name: 'Scoped native profile',
          permissions: ['jrc_contact_center_view'],
        },
      ],
    });
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'permissions', state: 'native_module' },
        context: {
          ...context,
          native_links: { permissions: true, role_editor: true },
        },
      },
      global: { stubs: { Dialog, RouterLink: true, NativeRoleEditor: true } },
    });
    await flushPromises();
    await wrapper.get('select').setValue(9);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.find('[data-dialog]').exists()).toBe(true);
    expect(wrapper.get('[data-dialog]').attributes('width')).toBe('5xl');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(wrapper.find('[data-dialog]').exists()).toBe(true);
    expect(API.saveUnit).not.toHaveBeenCalled();
  });

  it('preserves a failed creation draft and persists the reviewed values on retry', async () => {
    const wrapper = mountSection();
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-dialog]').attributes('width')).toBe('2xl');
    const inputs = wrapper.findAll('[data-dialog] input');
    await inputs[0].setValue('Synthetic unit');
    await inputs[1].setValue('SYNTHETIC');
    API.saveUnit.mockRejectedValueOnce({
      response: { data: { message: 'Conflict' } },
    });
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toBe('Conflict');
    expect(inputs[0].element.value).toBe('Synthetic unit');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.saveUnit).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ name: 'Synthetic unit', code: 'SYNTHETIC' }),
      undefined,
      {}
    );
    expect(wrapper.find('[data-dialog]').exists()).toBe(false);
  });

  it('edits loaded values without changing the list object before persistence', async () => {
    const unit = {
      id: 10,
      revision: 'a'.repeat(64),
      name: 'Original',
      code: 'ORIGINAL',
      kind: 'sac',
      timezone: 'UTC',
      status: 'active',
      settings: {},
    };
    API.units.mockResolvedValue({ data: { items: [unit] } });
    const wrapper = mountSection();
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-dialog] input').setValue('Revised');
    expect(unit.name).toBe('Original');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.saveUnit).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({ name: 'Revised', timezone: 'UTC' }),
      10,
      { expected_revision: 'a'.repeat(64) }
    );
  });

  it('restores pagination and filters from the URL and clears them explicitly', async () => {
    mocks.route.query = {
      units_page: '2',
      units_q: 'finance',
      units_status: 'inactive',
    };
    const wrapper = mountSection();
    await flushPromises();
    expect(API.units).toHaveBeenCalledWith('1', {
      page: 2,
      per_page: 20,
      q: 'finance',
      status: 'inactive',
    });
    await wrapper.findAll('form button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: { units_page: 1, units_q: undefined, units_status: undefined },
    });
  });

  it('does not present fake controls or counters for a pending provider capability', async () => {
    const wrapper = mountSection('ivr', 'pending_contract');
    await flushPromises();
    expect(wrapper.find('[data-create]').exists()).toBe(false);
    expect(wrapper.find('form').exists()).toBe(false);
    expect(API.administrativeList).not.toHaveBeenCalled();
    expect(wrapper.get('[role="status"]').text()).toBe(
      'JRC_CONTACT_CENTER.ADMIN.PENDING'
    );
  });

  it('prevents a repeated submit while persistence is in flight', async () => {
    let finish;
    API.saveUnit.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = mountSection();
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-dialog]').trigger('submit');
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.saveUnit).toHaveBeenCalledTimes(1);
    finish({ data: {} });
    await flushPromises();
  });

  it('announces a saved resource before awaiting its list reload', async () => {
    const wrapper = mountSection();
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    const inputs = wrapper.findAll('[data-dialog] input');
    await inputs[0].setValue('Synthetic unit');
    await inputs[1].setValue('SYNTHETIC');
    let finish;
    API.units.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(wrapper.find('[data-dialog]').exists()).toBe(false);
    expect(wrapper.emitted('changed')).toHaveLength(1);
    finish({ data: { items: [], meta: { page: 1, pages: 0, total: 0 } } });
    await flushPromises();
    expect(wrapper.emitted('changed')).toHaveLength(1);
  });

  it('announces a closed native role editor before awaiting its catalog reload', async () => {
    CustomRoleAPI.get.mockResolvedValue({
      data: [
        {
          id: 9,
          name: 'Native profile',
          permissions: ['jrc_contact_center_view'],
        },
      ],
    });
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'permissions', state: 'native_module' },
        context: {
          ...context,
          native_links: { permissions: true, role_editor: true },
        },
      },
      global: { stubs: { Dialog, RouterLink: true, NativeRoleEditor: true } },
    });
    await flushPromises();
    await wrapper.get('select').setValue(9);
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    let finish;
    CustomRoleAPI.get.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    wrapper.findComponent({ name: 'NativeRoleEditor' }).vm.$emit('close');
    await flushPromises();
    expect(wrapper.find('[data-dialog]').exists()).toBe(false);
    expect(wrapper.emitted('changed')).toHaveLength(1);
    finish({ data: [] });
    await flushPromises();
    expect(wrapper.emitted('changed')).toHaveLength(1);
  });

  it('discards late administrative data after switching account', async () => {
    let finish;
    API.administration
      .mockImplementationOnce(
        () =>
          new Promise(resolve => {
            finish = resolve;
          })
      )
      .mockResolvedValueOnce({
        data: { cards: [], capabilities: {}, provider: {} },
      });
    const wrapper = mount(ControlDeskPage, {
      global: { stubs: { RouterLink: true } },
    });
    mocks.route.params.accountId = '2';
    await flushPromises();
    finish({
      data: {
        cards: [{ key: 'general', state: 'available', count: 999 }],
        capabilities: { configure: true },
        provider: {},
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-card="general"]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('999');
  });

  it('restores the selected native team tab from the URL', async () => {
    mocks.route.query = { queues_tab: 'teams', teams_q: 'support' };
    API.administrativeList.mockResolvedValueOnce({
      data: {
        items: [{ id: 25, name: 'SYNTHETIC existing team' }],
        agents: [],
        can_manage: true,
      },
    });
    TeamsAPI.getAgents.mockResolvedValueOnce({ data: [] });
    const wrapper = mountSection('queues');
    await flushPromises();
    expect(API.administrativeList).toHaveBeenCalledWith(
      '1',
      'teams',
      expect.objectContaining({ q: 'support' })
    );
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-dialog]').attributes('title')).toBe(
      'JRC_CONTACT_CENTER.ADMIN.RESOURCES.teams — JRC_CONTACT_CENTER.ADMIN.EDIT'
    );
    expect(wrapper.get('legend').classes()).toContain('text-n-slate-12');
  });

  it('restores independent searches, status and pagination when switching between teams and queues', async () => {
    mocks.route.query = {
      queues_tab: 'teams',
      teams_q: 'SYNTHETIC team search',
      teams_status: 'inactive',
      teams_page: 3,
      queues_q: 'SYNTHETIC queue search',
      queues_status: 'active',
      queues_page: 2,
    };
    const wrapper = mountSection('queues');
    await flushPromises();
    expect(API.administrativeList).toHaveBeenLastCalledWith('1', 'teams', {
      page: 3,
      per_page: 20,
      q: 'SYNTHETIC team search',
      status: 'inactive',
    });
    mocks.route.query.queues_tab = 'queues';
    await flushPromises();
    expect(API.queues).toHaveBeenLastCalledWith('1', {
      page: 2,
      per_page: 20,
      q: 'SYNTHETIC queue search',
      status: 'active',
    });
    expect(wrapper.get('input[type="search"]').element.value).toBe(
      'SYNTHETIC queue search'
    );
    mocks.route.query.queues_tab = 'teams';
    await flushPromises();
    expect(API.administrativeList).toHaveBeenLastCalledWith('1', 'teams', {
      page: 3,
      per_page: 20,
      q: 'SYNTHETIC team search',
      status: 'inactive',
    });
    expect(wrapper.get('input[type="search"]').element.value).toBe(
      'SYNTHETIC team search'
    );
    expect(mocks.route.query.queues_page).toBe(2);
    expect(mocks.replace).not.toHaveBeenCalled();
  });

  it('uses the existing separate supervision popup from an authorized team row and refreshes its saved summary', async () => {
    mocks.route.query.queues_tab = 'teams';
    API.administrativeList.mockResolvedValueOnce({
      data: {
        can_manage: true,
        items: [
          {
            id: 25,
            name: 'SYNTHETIC team',
            native_member_count: 2,
            primary_supervisor: 'SYNTHETIC supervisor',
            additional_supervisor_count: 1,
          },
        ],
      },
    });
    const wrapper = mountSection('queues', 'available', {
      ...context,
      native_links: { access_editor: true },
    });
    await flushPromises();
    const editor = wrapper.findComponent(TeamSupervisionEditor);
    expect(editor.props()).toMatchObject({
      accountId: '1',
      teamId: '25',
      teamName: 'SYNTHETIC team',
    });
    expect(
      wrapper.get('[data-summary-field="native_member_count"]').text()
    ).toBe('2');
    expect(
      wrapper.get('[data-summary-field="primary_supervisor"]').text()
    ).toBe('SYNTHETIC supervisor');
    expect(
      wrapper.get('[data-team-supervision-open="25"]').element.closest('form')
    ).toBeNull();
    API.administrativeList.mockResolvedValueOnce({
      data: {
        can_manage: true,
        items: [
          {
            id: 25,
            name: 'SYNTHETIC team',
            native_member_count: 2,
            primary_supervisor: null,
            additional_supervisor_count: 0,
          },
        ],
      },
    });
    editor.vm.$emit('changed');
    await flushPromises();
    expect(
      wrapper.get('[data-summary-field="primary_supervisor"]').text()
    ).toBe('JRC_CONTACT_CENTER.TEAM_SUPERVISION.NONE');
    expect(TeamsAPI.updateAgents).not.toHaveBeenCalled();
    expect(API.saveQueueMembership).not.toHaveBeenCalled();
  });

  it('clears old summaries after a profile change and ignores the previous in-flight team response', async () => {
    mocks.route.query.queues_tab = 'teams';
    let finish;
    API.administrativeList.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = mountSection('queues');
    await flushPromises();
    API.administrativeList.mockRejectedValueOnce({ response: { status: 403 } });
    mocks.user.value = { ...mocks.user.value, id: 9 };
    await flushPromises();
    finish({
      data: {
        can_manage: true,
        items: [
          {
            id: 25,
            name: 'SYNTHETIC old private team',
            native_member_count: 99,
          },
        ],
      },
    });
    await flushPromises();
    expect(API.administrativeList).toHaveBeenCalledTimes(2);
    expect(wrapper.text()).not.toContain('SYNTHETIC old private team');
    expect(
      wrapper.find('[data-summary-field="native_member_count"]').exists()
    ).toBe(false);
    expect(wrapper.find('[data-create]').exists()).toBe(false);
  });

  it('clears private team summaries when the supervision popup reports a denied request', async () => {
    mocks.route.query.queues_tab = 'teams';
    API.administrativeList.mockResolvedValueOnce({
      data: {
        can_manage: true,
        items: [
          {
            id: 25,
            name: 'SYNTHETIC team',
            native_member_count: 2,
            primary_supervisor: 'SYNTHETIC private supervisor',
            additional_supervisor_count: 1,
          },
        ],
      },
    });
    const wrapper = mountSection('queues', 'available', {
      ...context,
      native_links: { access_editor: true },
    });
    await flushPromises();
    expect(wrapper.text()).toContain('SYNTHETIC private supervisor');
    API.administrativeList.mockRejectedValueOnce({ response: { status: 403 } });
    wrapper.findComponent(TeamSupervisionEditor).vm.$emit('denied');
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC private supervisor');
    expect(
      wrapper.find('[data-summary-field="native_member_count"]').exists()
    ).toBe(false);
    expect(wrapper.find('[data-team-supervision-open]').exists()).toBe(false);
    expect(wrapper.find('[data-create]').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.COMMON.ERROR'
    );
  });

  it.each([
    ['provider', 'active', 'PROVIDER', 'ACTIVE'],
    ['round_robin', 'inactive', 'ROUND_ROBIN', 'INACTIVE'],
  ])(
    'shows the authorized queue strategy %s and local status %s without provider confirmation',
    async (strategy, status, strategyLabel, statusLabel) => {
      mocks.route.query = {
        queues_q: 'SYNTHETIC scoped',
        queues_status: status,
        queues_page: 2,
      };
      API.queues.mockResolvedValueOnce({
        data: {
          items: [
            {
              id: 12,
              name: 'SYNTHETIC scoped queue',
              code: 'QUEUE',
              unit_name: 'Authorized unit',
              service_kind: 'voice',
              strategy,
              status,
            },
          ],
        },
      });
      const wrapper = mountSection('queues');
      await flushPromises();
      const row = wrapper.get('[data-resource-id="12"]');
      expect(row.get('[data-queue-strategy]').text()).toBe(
        `JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.${strategyLabel}`
      );
      expect(row.get('[data-queue-status]').text()).toBe(
        `JRC_CONTACT_CENTER.ADMIN.${statusLabel}`
      );
      expect(row.text()).toContain('Authorized unit');
      expect(row.text()).toContain('JRC_CONTACT_CENTER.ADMIN.VOICE');
      expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.ADMIN.LOCAL_ONLY');
      expect(wrapper.find('[data-publish]').exists()).toBe(false);
      expect(API.queues).toHaveBeenCalledWith('1', {
        page: 2,
        per_page: 20,
        q: 'SYNTHETIC scoped',
        status,
      });
      expect(API.queueMemberships).not.toHaveBeenCalled();
      expect(API.saveQueue).not.toHaveBeenCalled();
    }
  );

  it('preserves unfamiliar queue values as escaped text instead of inferring a strategy or applied state', async () => {
    API.queues.mockResolvedValueOnce({
      data: {
        items: [
          {
            id: 12,
            name: 'SYNTHETIC scoped queue',
            strategy: 'SYNTHETIC <future-strategy>',
            status: 'SYNTHETIC <future-status>',
          },
        ],
      },
    });
    const wrapper = mountSection('queues');
    await flushPromises();
    const summary = wrapper.get('[data-queue-summary]');
    expect(summary.get('[data-queue-strategy]').text()).toBe(
      'SYNTHETIC <future-strategy>'
    );
    expect(summary.get('[data-queue-status]').text()).toBe(
      'SYNTHETIC <future-status>'
    );
    expect(summary.find('future-strategy, future-status').exists()).toBe(false);
    expect(summary.text()).not.toContain(
      'JRC_CONTACT_CENTER.CONFIGURATION_AUDIT.ROUND_ROBIN'
    );
    expect(summary.text()).not.toContain('JRC_CONTACT_CENTER.ADMIN.ACTIVE');
    expect(API.saveQueue).not.toHaveBeenCalled();
  });

  it('does not manufacture a strategy or status when the queue response omits them', async () => {
    API.queues.mockResolvedValueOnce({
      data: {
        items: [
          { id: 12, name: 'SYNTHETIC missing metadata' },
          {
            id: 13,
            name: 'SYNTHETIC empty metadata',
            strategy: null,
            status: null,
          },
        ],
      },
    });
    const wrapper = mountSection('queues');
    await flushPromises();
    expect(wrapper.findAll('[data-resource-row]')).toHaveLength(2);
    expect(wrapper.find('[data-queue-summary]').exists()).toBe(false);
    expect(API.queueMemberships).not.toHaveBeenCalled();
  });

  it('keeps queue metadata out of other resource summaries', async () => {
    API.units.mockResolvedValueOnce({
      data: {
        items: [{ id: 1, name: 'SYNTHETIC unit', status: 'active' }],
        meta: { page: 1, pages: 1, total: 1 },
      },
    });
    const wrapper = mountSection('general');
    await flushPromises();
    expect(wrapper.get('[data-resource-id="1"]').text()).toContain(
      'SYNTHETIC unit'
    );
    expect(wrapper.find('[data-queue-summary]').exists()).toBe(false);
  });

  it.each([
    [null, '22', 'brd:queue:22'],
    ['brd:queue:12', '', null],
    ['legacy-42', null, undefined],
  ])(
    'edits a voice mapping and preserves reserved references %s',
    async (externalRef, input, expected) => {
      API.queues.mockResolvedValue({
        data: {
          items: [
            {
              id: 12,
              revision: 'a'.repeat(64),
              name: 'Sales',
              code: 'VOICE',
              unit_id: 1,
              service_kind: 'voice',
              strategy: 'provider',
              status: 'active',
              external_ref: externalRef,
            },
          ],
        },
      });
      const wrapper = mountSection('queues');
      await flushPromises();
      await wrapper.get('[data-edit]').trigger('click');
      await flushPromises();
      const field = wrapper.find('input[name="external_ref"]');
      if (input === null) expect(field.exists()).toBe(false);
      else await field.setValue(input);
      await wrapper.get('[data-dialog]').trigger('submit');
      await flushPromises();
      expect(API.saveQueue.mock.calls.at(-1)[1].external_ref).toBe(expected);
    }
  );

  it('preserves a non-voice queue channel while editing its name', async () => {
    API.queues.mockResolvedValue({
      data: {
        items: [
          {
            id: 12,
            revision: 'a'.repeat(64),
            name: 'Original',
            code: 'CHAT',
            unit_id: 1,
            service_kind: 'whatsapp',
            strategy: 'provider',
            status: 'active',
          },
        ],
      },
    });
    const wrapper = mountSection('queues');
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-dialog] input').setValue('Reviewed');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.saveQueue).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({ name: 'Reviewed', service_kind: 'whatsapp' }),
      12,
      { expected_revision: 'a'.repeat(64) }
    );
  });

  it('identifies backend-rejected fields without losing the draft', async () => {
    const wrapper = mountSection();
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    await wrapper.get('[name="name"]').setValue('Reviewed');
    await wrapper.get('[name="code"]').setValue('DUPLICATE');
    API.saveUnit.mockRejectedValueOnce({
      response: { data: { message: 'Conflict', attributes: ['code'] } },
    });
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[name="code"]').attributes('aria-invalid')).toBe(
      'true'
    );
    expect(wrapper.get('[name="name"]').element.value).toBe('Reviewed');
  });

  it('clears an incompatible business unit after changing the issuer', async () => {
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'general', state: 'available' },
        context: {
          ...context,
          corporate: {
            companies: [
              { id: 10, name: 'A' },
              { id: 20, name: 'B' },
            ],
            units: [{ id: 11, name: 'Unit A', company_id: 10 }],
          },
        },
      },
      global: { stubs: { Dialog, RouterLink: true } },
    });
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    await wrapper.get('[name="issuer_company_id"]').setValue('10');
    await wrapper.get('[name="business_unit_id"]').setValue('11');
    await wrapper.get('[name="issuer_company_id"]').setValue('20');
    expect(wrapper.get('[name="business_unit_id"]').element.value).toBe('');
  });

  it('keeps team membership writes independent from the team fields and queue assignment', async () => {
    mocks.route.query = { queues_tab: 'teams' };
    API.administrativeList.mockResolvedValue({
      data: {
        items: [
          {
            id: 4,
            name: 'Native team',
            description: 'Original',
            native_member_count: 0,
          },
        ],
        agents: [{ user_id: 8, name: 'Eligible member' }],
        can_manage: true,
      },
    });
    TeamsAPI.getAgents.mockResolvedValue({ data: [] });
    TeamsAPI.updateAgents.mockResolvedValue({ data: [] });
    const wrapper = mountSection('queues');
    await flushPromises();
    expect(
      wrapper.get('[data-summary-field="native_member_count"]').text()
    ).toBe('0');
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-team-tab="members"]').trigger('click');
    await wrapper.get('[data-team-member="8"]').setValue(true);
    await wrapper.get('[data-team-tab="general"]').trigger('click');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(TeamsAPI.update).not.toHaveBeenCalled();
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.ADMIN.TEAM_MEMBERS_UNSAVED'
    );
    let finishList;
    API.administrativeList.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finishList = resolve;
        })
    );
    await wrapper.get('[data-team-tab="members"]').trigger('click');
    await wrapper.get('[data-save-team-members]').trigger('click');
    await flushPromises();
    expect(TeamsAPI.updateAgents).toHaveBeenCalledWith({
      teamId: 4,
      agentsList: [8],
    });
    expect(wrapper.findAll('[data-dialog] [role="status"]')).toHaveLength(1);
    expect(wrapper.get('[data-dialog] [role="status"]').text()).toBe(
      'JRC_CONTACT_CENTER.COMMON.LOADING'
    );
    expect(wrapper.get('[data-dialog] fieldset').element.disabled).toBe(true);
    finishList({
      data: {
        items: [
          {
            id: 4,
            name: 'Native team',
            description: 'Original',
            native_member_count: 1,
          },
        ],
        agents: [{ user_id: 8, name: 'Eligible member' }],
        can_manage: true,
      },
    });
    await flushPromises();
    expect(wrapper.findAll('[data-dialog] [role="status"]')).toHaveLength(1);
    expect(wrapper.get('[data-dialog] [role="status"]').text()).toBe(
      'JRC_CONTACT_CENTER.ADMIN.TEAM_MEMBERS_SAVED'
    );
    expect(wrapper.get('[data-dialog] fieldset').element.disabled).toBe(false);
    expect(TeamsAPI.update).not.toHaveBeenCalled();
    expect(API.saveQueueMembership).not.toHaveBeenCalled();
    expect(wrapper.find('[data-dialog]').exists()).toBe(true);
    expect(API.administrativeList).toHaveBeenCalledTimes(2);
    expect(API.administrativeList).toHaveBeenLastCalledWith('1', 'teams', {
      page: 1,
      per_page: 20,
      q: '',
      status: '',
    });
    expect(
      wrapper.get('[data-summary-field="native_member_count"]').text()
    ).toBe('1');
  });

  it('preserves general, member and linked queue drafts across the composite team tabs without automatic writes', async () => {
    mocks.route.query = { queues_tab: 'teams' };
    API.administrativeList.mockResolvedValue({
      data: {
        items: [{ id: 4, name: 'Native team', description: 'Original' }],
        agents: [{ user_id: 8, name: 'Eligible member' }],
        can_manage: true,
      },
    });
    TeamsAPI.getAgents.mockResolvedValue({ data: [] });
    const linkedPanel = {
      setup: () => ({ selection: ref('') }),
      template: '<input v-model="selection" data-linked-draft />',
    };
    const wrapper = mountSection(
      'queues',
      'available',
      { ...context, native_links: { access_editor: true } },
      {
        TeamQueueLinksPanel: linkedPanel,
        TeamQueueLinksEditor: true,
        TeamSupervisionEditor: true,
        TeamQueuePolicies: true,
      }
    );
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    expect(wrapper.findAll('[data-team-tab]')).toHaveLength(6);
    expect(wrapper.get('[data-dialog]').attributes('width')).toBe('5xl');
    expect(wrapper.get('[data-team-configuration-tabs]').classes()).toContain(
      'lg:grid-cols-6'
    );
    await wrapper.get('[name="name"]').setValue('SYNTHETIC unsaved team');
    await wrapper.get('[data-team-tab="members"]').trigger('click');
    await wrapper.get('[data-team-member="8"]').setValue(true);
    await wrapper.get('[data-team-tab="queues"]').trigger('click');
    await wrapper
      .get('[data-linked-draft]')
      .setValue('SYNTHETIC selected queue');
    await wrapper.get('[data-team-tab="hours"]').trigger('click');
    await wrapper.get('[data-team-tab="distribution"]').trigger('click');
    await wrapper.get('[data-team-tab="queues"]').trigger('click');
    expect(wrapper.get('[data-linked-draft]').element.value).toBe(
      'SYNTHETIC selected queue'
    );
    await wrapper.get('[data-team-tab="members"]').trigger('click');
    expect(wrapper.get('[data-team-member="8"]').element.checked).toBe(true);
    await wrapper.get('[data-team-tab="general"]').trigger('click');
    expect(wrapper.get('[name="name"]').element.value).toBe(
      'SYNTHETIC unsaved team'
    );
    expect(TeamsAPI.update).not.toHaveBeenCalled();
    expect(TeamsAPI.updateAgents).not.toHaveBeenCalled();
    expect(API.saveQueueMembership).not.toHaveBeenCalled();
  });

  it('keeps selected native team members on a failed write without granting queue roles', async () => {
    mocks.route.query = { queues_tab: 'teams' };
    API.administrativeList.mockResolvedValue({
      data: {
        items: [{ id: 4, name: 'Native team' }],
        agents: [{ user_id: 8, name: 'Eligible member' }],
        can_manage: true,
      },
    });
    TeamsAPI.getAgents.mockResolvedValue({ data: [] });
    TeamsAPI.updateAgents.mockRejectedValue({
      response: { data: { error: 'Denied' } },
    });
    const wrapper = mountSection('queues');
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-team-tab="members"]').trigger('click');
    await wrapper.get('[data-team-member="8"]').setValue(true);
    await wrapper.get('[data-save-team-members]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-team-member="8"]').element.checked).toBe(true);
    expect(wrapper.get('[role="alert"]').text()).toBe('Denied');
    expect(API.saveQueueMembership).not.toHaveBeenCalled();
  });

  it('requires explicit manager review before retrying a team removal and never sends a queue reassignment', async () => {
    mocks.route.query = { queues_tab: 'teams' };
    API.administrativeList.mockResolvedValue({
      data: {
        items: [{ id: 4, name: 'Native team' }],
        agents: [{ user_id: 8, name: 'Eligible member' }],
        can_manage: true,
      },
    });
    TeamsAPI.getAgents.mockResolvedValue({ data: [{ id: 8 }] });
    TeamsAPI.updateAgents
      .mockRejectedValueOnce({
        response: {
          status: 409,
          data: {
            error: 'team_roster_confirmation_required',
            review: {
              account_id: '1',
              team_id: '4',
              team_name: 'Native team',
              operation: 'update',
              queues: [
                {
                  queue_id: '2',
                  unit_id: '1',
                  queue_name: 'SYNTHETIC affected queue',
                  previous_count: 1,
                  remaining_count: 0,
                },
              ],
              review_token: 'synthetic-client-only-receipt',
            },
          },
        },
      })
      .mockResolvedValueOnce({ data: [] });
    const wrapper = mountSection('queues');
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-team-tab="members"]').trigger('click');
    await wrapper.get('[data-team-member="8"]').setValue(false);
    await wrapper.get('[data-save-team-members]').trigger('click');
    await flushPromises();
    expect(TeamsAPI.updateAgents).toHaveBeenCalledTimes(1);
    expect(wrapper.get('[data-save-team-members]').element.disabled).toBe(true);
    await wrapper.get('[data-team-manager-withdrawal-confirm]').setValue(true);
    await wrapper.get('[data-save-team-members]').trigger('click');
    await flushPromises();
    expect(TeamsAPI.updateAgents).toHaveBeenLastCalledWith({
      teamId: 4,
      agentsList: [],
      managerConfirmation: {
        confirmed: true,
        review_token: 'synthetic-client-only-receipt',
      },
    });
    expect(wrapper.find('[data-team-roster-withdrawal-review]').exists()).toBe(
      false
    );
    expect(API.saveQueueMembership).not.toHaveBeenCalled();
  });

  it('preserves a stale native unit draft and requires an explicitly reviewed reload before retry', async () => {
    API.units.mockResolvedValue({
      data: {
        items: [
          {
            id: 10,
            revision: 'a'.repeat(64),
            name: 'Original',
            code: 'REVIEW',
            kind: 'sac',
            timezone: 'UTC',
            status: 'active',
            settings: {},
          },
        ],
        meta: { page: 1, pages: 1, total: 1 },
      },
    });
    API.saveUnit.mockRejectedValueOnce({
      response: {
        status: 409,
        data: { error: 'stale_configuration_revision' },
      },
    });
    API.configurationRecord.mockResolvedValue({
      data: {
        item: {
          id: 10,
          revision: 'b'.repeat(64),
          name: 'Concurrent server version',
          code: 'REVIEW',
          settings: { private: 'DO-NOT-DISPLAY' },
        },
      },
    });
    const wrapper = mountSection();
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    await wrapper
      .get('[data-dialog] [name=name]')
      .setValue('Preserved reviewed draft');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[data-configuration-conflict]').text()).toContain(
      'CONFIGURATION_REVISION.CONFLICT'
    );
    expect(wrapper.get('[data-dialog] [name=name]').element.value).toBe(
      'Preserved reviewed draft'
    );
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.saveUnit).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-configuration-conflict] button').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-configuration-latest]').text()).toContain(
      'Concurrent server version'
    );
    expect(wrapper.get('[data-configuration-latest]').text()).not.toContain(
      'DO-NOT-DISPLAY'
    );
    expect(wrapper.get('[data-dialog] [name=name]').element.value).toBe(
      'Preserved reviewed draft'
    );
    await wrapper.get('[data-configuration-review]').setValue(true);
    await wrapper
      .get('[data-dialog] [name=name]')
      .setValue('Changed after review');
    expect(wrapper.get('[data-configuration-review]').element.checked).toBe(
      false
    );
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.saveUnit).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-configuration-review]').setValue(true);
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.saveUnit).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ name: 'Changed after review' }),
      10,
      { expected_revision: 'b'.repeat(64) }
    );
    expect(wrapper.find('[data-dialog]').exists()).toBe(false);
  });
});

describe('global ACW administrative popup revision', () => {
  const policy = (revision, voice = 180) => ({
    id: '1',
    revision,
    limits: { voice, whatsapp: 180 },
    voice_required: false,
  });
  it('identifies ACW as policy configuration instead of a new native record', async () => {
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: policy('a'.repeat(64)) },
    });
    const wrapper = mountSection('closures');
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-dialog]').attributes('title')).toBe(
      'JRC_CONTACT_CENTER.ACW_RULES.CONFIGURATION_TITLE'
    );
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
  });
  it('preserves HH:MM input and compares both states in seconds before an explicit retry', async () => {
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: policy('a'.repeat(64)) },
    });
    API.acwPolicy.mockResolvedValueOnce({
      data: { item: policy('b'.repeat(64), 300) },
    });
    API.updateAcwPolicy.mockRejectedValueOnce({
      response: {
        status: 409,
        data: { error: 'stale_configuration_revision' },
      },
    });
    API.updateAcwPolicy.mockResolvedValueOnce({ data: {} });
    const wrapper = mountSection('closures');
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    await wrapper.get('[name="voice"]').setValue('00:04');
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.updateAcwPolicy).toHaveBeenCalledWith(
      '1',
      { voice: 240, whatsapp: 180 },
      { voice_required: false, expected_revision: 'a'.repeat(64) }
    );
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.updateAcwPolicy).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-configuration-conflict] button').trigger('click');
    await flushPromises();
    expect(wrapper.get('[name="voice"]').element.value).toBe('00:04');
    const compared = wrapper.get('[data-configuration-latest]').text();
    expect(compared).toContain('300');
    expect(compared).toContain('240');
    expect(compared).toContain('CONFIGURATION_AUDIT.NO');
    await wrapper.get('[data-configuration-review]').setValue(true);
    await wrapper.get('[name="voice"]').setValue('00:05');
    expect(wrapper.get('[data-configuration-review]').element.checked).toBe(
      false
    );
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.updateAcwPolicy).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-configuration-review]').setValue(true);
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.updateAcwPolicy).toHaveBeenLastCalledWith(
      '1',
      { voice: 300, whatsapp: 180 },
      { voice_required: false, expected_revision: 'b'.repeat(64) }
    );
  });
  it('does not bypass a missing native policy revision', async () => {
    API.acwPolicy.mockResolvedValueOnce({ data: { item: policy('') } });
    const wrapper = mountSection('closures');
    await flushPromises();
    await wrapper.get('[data-create]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.updateAcwPolicy).not.toHaveBeenCalled();
    expect(wrapper.get('[data-configuration-conflict]').exists()).toBe(true);
  });

  it('passes only an explicitly confirmed review with the unchanged native membership draft', async () => {
    mocks.route.query = { queues_tab: 'memberships' };
    const row = {
      id: '2',
      queue_id: '3',
      queue_name: 'SYNTHETIC last queue',
      account_user_id: '4',
      user_name: 'SYNTHETIC operator',
      participates: true,
      supervises: false,
      active: true,
      priority: 10,
      revision: 'a'.repeat(64),
    };
    API.queueMemberships.mockResolvedValue({
      data: {
        items: [row],
        meta: { total: 1, page: 1, pages: 1 },
        agents: [
          { account_user_id: '4', name: 'SYNTHETIC operator', eligible: true },
        ],
      },
    });
    API.configurationRecord.mockResolvedValue({ data: { item: row } });
    API.saveQueueMembership.mockRejectedValueOnce({
      response: {
        data: {
          error: 'last_eligible_confirmation_required',
          review: {
            account_id: '1',
            membership_id: '2',
            queue_id: '3',
            queue_name: row.queue_name,
            previous_count: 1,
            remaining_count: 0,
            review_token: 'synthetic-client-only-receipt',
          },
        },
      },
    });
    API.saveQueueMembership.mockResolvedValueOnce({ data: {} });
    const wrapper = mountSection('queues');
    await flushPromises();
    await wrapper.get('[data-edit]').trigger('click');
    await flushPromises();
    const active = wrapper
      .findAll('label')
      .find(node => node.text() === 'JRC_CONTACT_CENTER.ADMIN.ACTIVE')
      .find('input');
    await active.setValue(false);
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[data-queue-withdrawal-review]').exists()).toBe(true);
    expect(API.saveQueueMembership).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-dialog]').trigger('submit');
    expect(API.saveQueueMembership).toHaveBeenCalledTimes(1);
    await wrapper.get('[data-manager-withdrawal-confirm]').setValue(true);
    await wrapper.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.saveQueueMembership).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ active: false }),
      '2',
      {
        expected_revision: 'a'.repeat(64),
        manager_confirmation: {
          confirmed: true,
          review_token: 'synthetic-client-only-receipt',
        },
      }
    );
  });
  it('shows the Call Center team source status without editing the native roster or hiding the team', async () => {
    mocks.route.query.queues_tab = 'teams';
    API.administrativeList.mockResolvedValue({
      data: {
        items: [{ id: 7, name: 'SYNTHETIC native team', cc_active: false }],
        can_manage: true,
      },
    });
    const wrapper = mountSection('queues');
    await wrapper.setProps({
      context: { ...context, native_links: { access_editor: true } },
    });
    await flushPromises();
    expect(wrapper.get('[data-team-source-status]').text()).toContain(
      'JRC_CONTACT_CENTER.ACCESS.TEAM_INACTIVE'
    );
    await wrapper.get('[data-manage-team-authority]').trigger('click');
    expect(mocks.replace).toHaveBeenCalledWith({
      name: 'jrc_contact_center_admin_section',
      params: { accountId: '1', section: 'permissions' },
      query: {
        permission_scope: 'teams',
        access_teams_q: 'SYNTHETIC native team',
        access_teams_page: 1,
      },
    });
    expect(TeamsAPI.updateAgents).not.toHaveBeenCalled();
  });

  it('does not expose team-source authorization management to a configure-only actor', async () => {
    mocks.route.query.queues_tab = 'teams';
    API.administrativeList.mockResolvedValue({
      data: {
        items: [{ id: 7, name: 'SYNTHETIC native team', cc_active: false }],
        can_manage: true,
      },
    });
    const wrapper = mountSection('queues');
    await flushPromises();
    expect(wrapper.find('[data-manage-team-authority]').exists()).toBe(false);
    expect(wrapper.get('[data-team-source-status]').text()).toContain(
      'JRC_CONTACT_CENTER.ACCESS.TEAM_INACTIVE'
    );
  });
});

describe('native PABX observation destination from the existing administrative card', () => {
  it('preserves query context and offers only the existing read-only route with current control capability', async () => {
    mocks.route.query.preserved = 'native-proof';
    const wrapper = mount(AdministrationSection, {
      props: {
        accountId: '1',
        card: { key: 'pabx', state: 'available' },
        context,
      },
      global: {
        stubs: {
          Dialog,
          RouterLink: { props: ['to'], template: '<a><slot /></a>' },
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.getComponent('[data-native-pabx-observations-link]').props('to')
    ).toEqual({
      name: 'jrc_contact_center_pabx_configuration',
      params: { accountId: '1' },
      query: { preserved: 'native-proof' },
    });
    await wrapper.setProps({
      card: { key: 'approvals', state: 'native_module' },
      context: { ...context, native_links: { approvals: true } },
    });
    await flushPromises();
    expect(
      wrapper.getComponent('[data-native-contact-center-approvals]').props('to')
    ).toEqual({
      name: 'jrc_approvals',
      params: { accountId: '1' },
      query: { module_key: 'contact_center' },
    });
    expect(API.saveUnit).not.toHaveBeenCalled();
    expect(API.saveQueue).not.toHaveBeenCalled();
  });
  it('does not infer control or infrastructure access from native administrative card visibility', async () => {
    const wrapper = mountSection('pabx');
    await wrapper.setProps({
      context: {
        ...context,
        capabilities: { configure: false, supervise: false },
        native_links: {},
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-native-pabx-observations-link]').exists()).toBe(
      false
    );
    expect(wrapper.find('[data-native-pabx-settings]').exists()).toBe(false);
    await wrapper.setProps({
      card: { key: 'approvals', state: 'native_module' },
    });
    await flushPromises();
    expect(
      wrapper.find('[data-native-contact-center-approvals]').exists()
    ).toBe(false);
  });
});

describe('native administrative counter errors remain independent from panel access', () => {
  const mountOverview = () =>
    mount(ControlDeskPage, {
      global: {
        stubs: {
          RouterLink: { template: '<a><slot /></a>' },
          RecentConfigurationActivity: true,
          AdministrationPendingAlerts: true,
        },
      },
    });
  const panel = count => ({
    data: {
      cards: [
        {
          key: 'queues',
          state: 'available',
          count,
          ...(count === 999 ? { count_error: true } : {}),
        },
        { key: 'general', state: 'available', count: 3 },
      ],
      capabilities: {},
      provider: { configured: false },
    },
  });

  it('keeps authorized native cards usable while marking one failed count without stale or fictitious zero', async () => {
    API.administration.mockReset().mockResolvedValue(panel(999));
    const wrapper = mountOverview();
    await flushPromises();
    expect(
      wrapper.get('[data-card="queues"] [data-card-count-error]').text()
    ).toBe('JRC_CONTACT_CENTER.ADMIN.COUNTER_UNAVAILABLE');
    expect(wrapper.get('[data-card="queues"]').text()).not.toContain('999');
    expect(wrapper.find('[data-card="queues"] .text-xl').exists()).toBe(false);
    expect(wrapper.get('[data-card="general"] .text-xl').text()).toBe('3');
  });

  it('retries through the existing panel refresh and distinguishes an observed zero from an unavailable count', async () => {
    API.administration
      .mockReset()
      .mockResolvedValueOnce(panel(999))
      .mockResolvedValueOnce(panel(0));
    const wrapper = mountOverview();
    await flushPromises();
    await wrapper.get('button').trigger('click');
    await flushPromises();
    expect(API.administration).toHaveBeenCalledTimes(2);
    expect(wrapper.find('[data-card-count-error]').exists()).toBe(false);
    expect(wrapper.get('[data-card="queues"] .text-xl').text()).toBe('0');
    expect(wrapper.get('[data-card="general"] .text-xl').text()).toBe('3');
  });

  it('shows the server observation time separately from the provider synchronization time', async () => {
    const value = panel(0);
    value.data.observed_at = '2026-11-30T12:30:00Z';
    value.data.provider.last_sync_at = '2026-11-29T10:00:00Z';
    API.administration.mockReset().mockResolvedValue(value);
    const wrapper = mountOverview();
    await flushPromises();
    const observed = wrapper.get('[data-admin-observed-at]');
    expect(observed.text()).toContain(
      'JRC_CONTACT_CENTER.NATIVE_PABX.OBSERVED_UTC'
    );
    expect(observed.get('time').attributes('datetime')).toBe(
      '2026-11-30T12:30:00.000Z'
    );
    expect(observed.text()).not.toContain(value.data.provider.last_sync_at);
    expect(wrapper.text()).toContain(value.data.provider.last_sync_at);
  });

  it('removes the previous observation when refresh fails and shows the next successful reading', async () => {
    const initial = panel(3);
    initial.data.observed_at = '2026-11-30T12:30:00Z';
    const refreshed = panel(0);
    refreshed.data.observed_at = '2026-11-30T12:35:00Z';
    API.administration
      .mockReset()
      .mockResolvedValueOnce(initial)
      .mockRejectedValueOnce(new Error('Synthetic read failure'))
      .mockResolvedValueOnce(refreshed);
    const wrapper = mountOverview();
    await flushPromises();
    expect(wrapper.find('[data-admin-observed-at]').exists()).toBe(true);
    await wrapper.get('button').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-admin-observed-at]').exists()).toBe(false);
    expect(wrapper.find('[data-card="queues"]').exists()).toBe(false);
    await wrapper.get('button').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-admin-observed-at] time').text()).toBe(
      '2026-11-30T12:35:00.000Z'
    );
  });

  it.each([null, '', 'invalid-time'])(
    'does not manufacture an observation time for %s',
    async observedAt => {
      const value = panel(0);
      value.data.observed_at = observedAt;
      API.administration.mockReset().mockResolvedValue(value);
      const wrapper = mountOverview();
      await flushPromises();
      expect(wrapper.find('[data-admin-observed-at]').exists()).toBe(false);
      expect(wrapper.get('[data-card="queues"] .text-xl').text()).toBe('0');
    }
  );
});

describe('automatic PABX reads in the Control Desk', () => {
  const authorized = {
    ...context,
    capabilities: { ...context.capabilities, administer: true },
  };
  const local = {
    account_id: 1,
    state: 'ok',
    items: [],
    units: [{ id: 4, name: 'Unit' }],
  };
  beforeEach(() => {
    API.administrativeList.mockResolvedValue({
      data: { account_id: 1, items: [] },
    });
    API.pabxEntries.mockImplementation(async (_, resource, params) => ({
      data: {
        ...local,
        unit_id: params.unit_id,
        observed_at: '2026-12-28T18:00:00Z',
        items: params.page
          ? [{ id: '7', name: resource + ' remote', status: 'same' }]
          : [],
      },
    }));
    API.pabxCatalog.mockResolvedValue({
      data: { ...local, missing: [], observed_at: '2026-12-28T18:00:00Z' },
    });
  });

  it.each(['numbers', 'ivr', 'extensions', 'queues', 'audio', 'hours'])(
    'opens %s with only its own remote review',
    async key => {
      const wrapper = mountSection(key, 'available', authorized, {
        AudioFolderLibrary: true,
        CalendarLibrary: true,
        ExtensionDesk: true,
      });
      await flushPromises();
      const panel = wrapper.get('[data-sync-resource="' + key + '"]');
      expect(panel.get('[data-pabx-connected]').text()).toContain('READ_OK');
      const reviews = API.pabxEntries.mock.calls.filter(call => call[2].page);
      if (key === 'queues') {
        expect(API.pabxCatalog).toHaveBeenCalledTimes(1);
        expect(reviews).toHaveLength(0);
      } else {
        expect(API.pabxCatalog).not.toHaveBeenCalled();
        expect(reviews).toHaveLength(1);
        expect(reviews[0].slice(0, 3)).toEqual([
          '1',
          key,
          { unit_id: 4, page: 1 },
        ]);
        expect(panel.text()).toContain(key + ' remote');
      }
      expect(API.syncPabxEntries).not.toHaveBeenCalled();
      expect(API.importPabxQueue).not.toHaveBeenCalled();
      expect(API.pabxPublication).not.toHaveBeenCalled();
    }
  );

  it('distinguishes missing connection settings from a publication denial', async () => {
    API.pabxEntries.mockResolvedValueOnce({
      data: { account_id: 1, state: 'unconfigured' },
    });
    const page = mountSection('numbers', 'available', authorized);
    await flushPromises();
    expect(page.text()).toContain('PABX_CATALOG.UNCONFIGURED');
    expect(page.text()).not.toContain('PABX_PUBLICATION.DENIED');
    expect(page.find('[data-pabx-connected]').exists()).toBe(false);
  });

  it('shows actual read status instead of the legacy pending label', async () => {
    API.administrativeList.mockResolvedValueOnce({
      data: {
        items: [{ configured: true, state: 'pending_external_homologation' }],
      },
    });
    const page = mountSection('pabx', 'available', authorized);
    await flushPromises();
    expect(page.text()).toContain('READ_OK');
    expect(page.text()).toContain('PABX_CONFIGURED');
    expect(page.text()).not.toContain('pending_external_homologation');
  });
});

describe('One PABX list per administrative card', () => {
  const dialogMethods = {
    showModal: HTMLDialogElement.prototype.showModal,
    close: HTMLDialogElement.prototype.close,
  };
  const unit = { id: 4, name: 'North' };
  const connection = {
    account_id: 1,
    state: 'ok',
    units: [unit],
    observed_at: '2026-12-29T11:30:00Z',
    missing: [],
    pages: 1,
  };
  const remote = {
    extensions: { id: '7', name: '3001', label: '3001 - Synthetic' },
    numbers: { id: '7', name: '08000000123', via: 'T', route_name: 'Morning' },
    ivr: {
      id: '7',
      name: 'Welcome',
      audio_id: '2',
      timeout: '5',
      ddr: '0',
      repeat: '2',
      options: [{ key: '1', redirect: 'F' }],
    },
    queues: {
      id: '7',
      name: 'Support',
      number: '6001',
      technical_name: '91',
      revision: 'r1',
      local: { id: 17, name: 'Support', unit: 'North', unit_id: 4 },
    },
  };
  const choices = {
    audio: [{ id: 8, external_id: '2', name: 'Audio', kind: 'aud' }],
    trunks: [8],
    categories: [],
    queues: [
      { id: 17, external_id: '7', name: 'Support' },
      { id: 18, external_id: null, name: 'Unlinked' },
    ],
    numbers: [
      {
        id: 17,
        external_id: '7',
        name: remote.numbers.name,
        description: 'Phone',
      },
    ],
    ivr: [{ ...remote.ivr, id: 17, external_id: '7' }],
    extensions: [
      {
        id: 17,
        external_id: '7',
        name: '3001',
        label: 'Synthetic',
        trunk: '8',
        recording: 'Y',
        area: '11',
      },
    ],
  };
  const render = async (resource, publish = true, monitor = false) => {
    const page = mountSection(resource, 'available', {
      ...context,
      units: [unit],
      capabilities: {
        ...context.capabilities,
        administer: true,
        publish,
        monitor,
      },
    });
    await flushPromises();
    return page;
  };
  const setupOptions = (options = choices) => {
    API.publicationOptions.mockImplementation(async (_, resource, params) => ({
      data: {
        ...connection,
        state: 'ready',
        unit_id: params.unit_id,
        choices: options,
        history: [],
      },
    }));
  };
  const entries = rows => {
    API.pabxEntries.mockImplementation(async (_, resource, params) => ({
      data: {
        ...connection,
        unit_id: params.unit_id,
        items: params.page ? rows() : [],
      },
    }));
  };
  beforeEach(() => {
    HTMLDialogElement.prototype.showModal = vi.fn();
    HTMLDialogElement.prototype.close = vi.fn();
    API.administrativeList.mockResolvedValue({
      data: {
        account_id: 1,
        items: [{ id: 41, extension: '83001', name: 'Private SIP' }],
      },
    });
    API.pabxEntries.mockImplementation(async (_, resource, params) => ({
      data: {
        ...connection,
        unit_id: params.unit_id,
        items: params.page ? [{ ...remote[resource], status: 'same' }] : [],
      },
    }));
    API.pabxCatalog.mockResolvedValue({
      data: { ...connection, items: [remote.queues], available: [] },
    });
    setupOptions();
  });
  afterEach(() => Object.assign(HTMLDialogElement.prototype, dialogMethods));

  it.each([
    ['extensions', '[data-name]', 'Synthetic'],
    ['numbers', '[data-number-description]', 'Phone'],
    ['queues', 'dialog input[inputmode="numeric"]', '6001'],
    ['ivr', '[data-ivr-key]', '1'],
  ])(
    'opens only the selected %s record in a scoped editor',
    async (resource, selector, value) => {
      const page = await render(resource);
      expect(page.text()).not.toContain('BRD_SUITE.TITLE');
      expect(page.text()).not.toContain('Private SIP');
      expect(page.find('[data-resource-row]').exists()).toBe(false);
      expect(page.findAll('[data-remote-id]')).toHaveLength(1);
      await page.get('[data-remote-edit]').trigger('click');
      await flushPromises();
      expect(page.get(selector).element.value).toBe(value);
      expect(API.publicationOptions).toHaveBeenLastCalledWith(
        '1',
        resource,
        { unit_id: 4 },
        expect.anything()
      );
      expect(API.syncPabxEntries).not.toHaveBeenCalled();
      expect(API.importPabxQueue).not.toHaveBeenCalled();
      expect(API.pabxPublication).not.toHaveBeenCalled();
    }
  );

  it.each(['extensions', 'numbers', 'ivr', 'queues'])(
    'keeps %s consultable when publication is forbidden',
    async resource => {
      const page = await render(resource, false);
      expect(page.get('[data-remote-id]').text()).toContain(
        remote[resource].name
      );
      expect(
        page
          .find('[data-remote-edit], [data-publish-open], [data-create-remote]')
          .exists()
      ).toBe(false);
      expect(API.publicationOptions).not.toHaveBeenCalled();
    }
  );
  it('shows scoped recording and trunk settings only for an exact imported extension', async () => {
    const page = await render('extensions');
    const row = page.get('[data-remote-id]');
    expect(row.text()).toContain('#8');
    expect(row.text()).toContain('PABX_CATALOG.YES');
    setupOptions({
      ...choices,
      trunks: [9],
      extensions: [{ ...choices.extensions[0], name: '3901' }],
    });
    await page.get('[data-review]').trigger('click');
    await flushPromises();
    expect(page.get('[data-remote-id]').text()).not.toContain('#8');
    expect(page.get('[data-remote-id]').text()).not.toContain(
      'PABX_CATALOG.YES'
    );
  });
  it('enriches an exact queue from a permitted monitor without exposing agent fields or keeping stale counts', async () => {
    const queue = {
      id: '7',
      name: '91',
      number: '6001',
      strategy: 'ringall',
      members: [{ name: 'Sensitive' }],
    };
    API.pabxMonitor
      .mockResolvedValueOnce({
        data: { ...connection, status: 'ok', queues: [queue] },
      })
      .mockResolvedValueOnce({
        data: {
          ...connection,
          status: 'ok',
          queues: [{ ...queue, number: '6002' }],
        },
      });
    const page = await render('queues', true, true);
    expect(page.get('[data-remote-id]').text()).toContain('V_ringall');
    expect(page.text()).not.toContain('Sensitive');
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    expect(page.get('[data-remote-id]').text()).not.toContain('V_ringall');
    expect(page.get('[data-remote-id]').text()).toContain('Support');
  });
  it('does not load live member data without the monitor capability', async () => {
    await render('queues');
    expect(API.pabxMonitor).not.toHaveBeenCalled();
  });
  it('prepares the signed review for a matched extension but requires consent before sending', async () => {
    const page = await render('extensions');
    await page.get('[data-remote-edit]').trigger('click');
    await flushPromises();
    API.pabxPublication.mockResolvedValueOnce({
      data: {
        state: 'review',
        account_id: 1,
        unit_id: 4,
        operation: 'update',
        revision: 'v2',
        expires: 1000,
      },
    });
    await page.get('[data-name]').setValue('Edited');
    await page.get('#extension-edit-form').trigger('submit');
    await flushPromises();
    expect(API.pabxPublication).toHaveBeenCalledWith(
      '1',
      'extensions',
      'review',
      {
        unit_id: 4,
        draft: expect.objectContaining({
          source: 17,
          extension: '3001',
          name: 'Edited',
        }),
      }
    );
    expect(page.get('[data-send]').element.disabled).toBe(true);
    expect(API.pabxPublication).toHaveBeenCalledTimes(1);
  });
  it('limits addition to new numbers in the selected unit', async () => {
    entries(() => [
      { ...remote.numbers, status: 'same' },
      { id: '8', name: '08000000124', revision: 'r2', status: 'new' },
    ]);
    const page = await render('numbers');
    const add = page
      .findAll('button')
      .find(b => b.text().includes('ADD_NUMBER'));
    await add.trigger('click');
    await flushPromises();
    expect(page.findAll('dialog [data-did]')).toHaveLength(1);
    expect(page.get('dialog [data-did]').text()).toContain('08000000124');
    expect(page.find('dialog [data-sync-unit]').exists()).toBe(false);
    expect(API.syncPabxEntries).not.toHaveBeenCalled();
    expect(API.pabxPublication).not.toHaveBeenCalled();
  });
  it('keeps the legacy SIP controls accessible separately', async () => {
    const page = await render('extensions');
    await page.get('[data-show-local]').trigger('click');
    expect(page.find('[data-remote-table]').exists()).toBe(false);
    expect(page.find('[data-resource-row]').exists()).toBe(true);
    await page.get('[data-show-remote]').trigger('click');
    await flushPromises();
    expect(page.find('[data-remote-table]').exists()).toBe(true);
  });
  it('requires explicit confirmation for exactly one local import and rechecks the link before editing', async () => {
    let saved = false;
    entries(() => [
      {
        ...remote.extensions,
        ...(saved ? { status: 'same' } : { status: 'new', revision: 'r1' }),
      },
      { id: '9', name: '3002', status: 'new', revision: 'r2' },
    ]);
    API.syncPabxEntries.mockImplementation(async () => {
      saved = true;
      return {
        data: {
          account_id: 1,
          unit_id: 4,
          count: 1,
          state: 'saved',
          provider_applied: false,
        },
      };
    });
    const page = await render('extensions');
    await page.get('[data-remote-edit]').trigger('click');
    expect(API.syncPabxEntries).not.toHaveBeenCalled();
    expect(API.publicationOptions).not.toHaveBeenCalled();
    await page.get('[data-confirm-edit]').trigger('click');
    await flushPromises();
    expect(API.syncPabxEntries).toHaveBeenCalledTimes(1);
    expect(API.syncPabxEntries).toHaveBeenCalledWith('1', 'extensions', {
      unit_id: 4,
      page: 1,
      items: [{ id: '7', revision: 'r1' }],
    });
    expect(page.get('[data-name]').element.value).toBe('Synthetic');
    expect(API.pabxPublication).not.toHaveBeenCalled();
  });
  it.each(['numbers', 'ivr'])(
    'reloads the authorized %s sources after saving a remote change',
    async resource => {
      let saved = false;
      const change = {
        ...remote[resource],
        revision: 'v3',
        status: 'changed',
        local: { name: 'Previous' },
      };
      entries(() => [saved ? { ...remote[resource], status: 'same' } : change]);
      setupOptions({ ...choices, [resource]: [] });
      API.syncPabxEntries.mockImplementationOnce(async () => {
        saved = true;
        setupOptions();
        return {
          data: {
            account_id: 1,
            unit_id: 4,
            count: 1,
            state: 'saved',
            provider_applied: false,
          },
        };
      });
      const page = await render(resource);
      await page.get('[data-remote-edit]').trigger('click');
      expect(API.syncPabxEntries).not.toHaveBeenCalled();
      await page.get('[data-confirm-edit]').trigger('click');
      await flushPromises();
      expect(
        page
          .find(
            resource === 'numbers'
              ? '[data-number-description]'
              : '[data-ivr-key]'
          )
          .exists()
      ).toBe(true);
      expect(API.pabxPublication).not.toHaveBeenCalled();
    }
  );
  it('refuses to edit when the remote record changes again during import', async () => {
    entries(() => [{ ...remote.extensions, status: 'new', revision: 'r1' }]);
    API.syncPabxEntries.mockResolvedValueOnce({
      data: {
        account_id: 1,
        unit_id: 4,
        count: 1,
        state: 'saved',
        provider_applied: false,
      },
    });
    const page = await render('extensions');
    await page.get('[data-remote-edit]').trigger('click');
    await page.get('[data-confirm-edit]').trigger('click');
    await flushPromises();
    expect(page.get('[role="alert"]').text()).toContain('STALE');
    expect(API.publicationOptions).not.toHaveBeenCalled();
  });
  it('does not start an edit on a stale receipt or another unit', async () => {
    entries(() => [{ ...remote.extensions, status: 'new', revision: 'r1' }]);
    API.syncPabxEntries.mockResolvedValue({
      data: {
        account_id: 1,
        unit_id: 9,
        count: 1,
        state: 'saved',
        provider_applied: false,
      },
    });
    const page = await render('extensions');
    await page.get('[data-remote-edit]').trigger('click');
    await page.get('[data-confirm-edit]').trigger('click');
    await flushPromises();
    expect(page.get('[role="alert"]').text()).toContain('UNCERTAIN');
    expect(API.publicationOptions).not.toHaveBeenCalled();
  });
  it('restricts selection to visible matches and clears it on account change', async () => {
    entries(() => [
      { ...remote.extensions, status: 'new', revision: 'r1' },
      { id: '9', name: '3002', status: 'new', revision: 'r2' },
    ]);
    const page = await render('extensions');
    await page.get('[data-search-page]').setValue('synthetic');
    await page.get('[data-select-page]').setValue(true);
    await page.get('[data-search-page]').setValue('');
    const boxes = page.findAll('tbody input');
    expect(boxes.map(input => input.element.checked)).toEqual([true, false]);
    await page.setProps({ accountId: '2' });
    await flushPromises();
    expect(page.find('[data-sync]').exists()).toBe(false);
    expect(page.text()).not.toContain('3001');
  });
  it('only offers new voice sources for creation, keeping the linked queues available as destinations', async () => {
    const page = await render('queues');
    await page.get('[data-create-remote]').trigger('click');
    await flushPromises();
    const source = page.get('[data-source]');
    expect(source.text()).toContain('Unlinked');
    expect(source.text()).not.toContain('Support');
    await source.setValue('18');
    expect(page.get('[data-review-write]').element.disabled).toBe(true);
    await page.get('[data-register-queue]').trigger('click');
    await flushPromises();
    expect(page.find('[data-dialog]').exists()).toBe(true);
    expect(page.find('[name="external_ref"]').exists()).toBe(false);
    expect(API.saveQueue).not.toHaveBeenCalled();
    await page.get('[data-dialog] input[name="name"]').setValue('Synthetic');
    await page.get('[data-dialog] input[name="code"]').setValue('synthetic');
    const item = {
      id: 99,
      unit_id: 4,
      service_kind: 'voice',
      name: 'Synthetic',
      external_ref: null,
    };
    API.saveQueue.mockResolvedValueOnce({ data: { account_id: 1, item } });
    setupOptions({
      ...choices,
      queues: [
        ...choices.queues,
        { id: 99, name: item.name, external_id: null },
      ],
    });
    await page.get('[data-dialog]').trigger('submit');
    await flushPromises();
    expect(API.saveQueue).toHaveBeenCalledTimes(1);
    expect(page.get('dialog').text()).toContain('QUEUE_REGISTERED');
    expect(page.find('[data-source]').exists()).toBe(false);
    expect(API.pabxPublication).not.toHaveBeenCalled();
  });
  it('confirms the new queue link and re-reads the remote queue before opening the editor', async () => {
    API.pabxCatalog.mockResolvedValueOnce({
      data: {
        ...connection,
        items: [{ ...remote.queues, local: null }],
        available: [],
      },
    });
    API.importPabxQueue.mockResolvedValueOnce({
      data: { account_id: 1, state: 'saved', provider_applied: false },
    });
    const page = await render('queues');
    await page.get('[data-link-edit]').trigger('click');
    expect(API.importPabxQueue).not.toHaveBeenCalled();
    await page.get('[data-target]').setValue('new');
    await page.get('[data-remote-id] form').trigger('submit');
    await flushPromises();
    expect(API.importPabxQueue).toHaveBeenCalledWith('1', {
      mode: 'create',
      remote_id: '7',
      revision: 'r1',
      unit_id: 4,
    });
    expect(page.get('dialog input[inputmode="numeric"]').element.value).toBe(
      '6001'
    );
    expect(API.pabxPublication).not.toHaveBeenCalled();
  });
  it.each(['queues', 'extensions', 'numbers', 'ivr'])(
    'refuses a mismatched %s publication source',
    async resource => {
      setupOptions({
        ...choices,
        [resource]: [{ ...choices[resource][0], external_id: '77' }],
      });
      const page = await render(resource);
      await page.get('[data-remote-edit]').trigger('click');
      await flushPromises();
      expect(
        page
          .find(
            '[data-name], [data-number-description], [data-ivr-key], dialog input[inputmode="numeric"]'
          )
          .exists()
      ).toBe(false);
      expect(API.pabxPublication).not.toHaveBeenCalled();
    }
  );
});
