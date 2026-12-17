import { beforeEach, describe, expect, it, vi } from 'vitest';
import { flushPromises, mount } from '@vue/test-utils';
import { reactive } from 'vue';
import { createStore } from 'vuex';
import { routeLocationKey } from 'vue-router';
import { createI18n } from 'vue-i18n';
import Panel from '../NativeResourcesPanel.vue';
const mocks = vi.hoisted(() => ({
  session: null,
  list: vi.fn(),
  read: vi.fn(),
  create: vi.fn(),
  update: vi.fn(),
  archive: vi.fn(),
  categories: vi.fn(),
}));
vi.mock('dashboard/api/serviceDeskResources', () => ({ default: mocks }));
vi.mock('../../composables/useServiceDesk', () => ({
  useServiceDesk: () => mocks.session,
}));
const context = () => ({
  account_id: '1',
  units: [{ id: '2' }],
  capabilities: {
    incidents: { index: true },
    assets: { index: true },
    changes: { index: true },
  },
});
const asset = () => ({
  id: '8',
  account_id: '1',
  unit_id: '2',
  resource_kind: 'asset',
  name: 'Router LAB',
  state: 'active',
  priority: 'normal',
  lock_version: 0,
  history: [],
  details: {},
  ticket_ids: [],
  permissions: { show: true, update: true, destroy: true },
});
const payload = items => ({
  contract_version: 1,
  account_id: '1',
  items,
  meta: { page: 1, per_page: 20, total: items.length },
});
const Button = {
  props: ['label', 'disabled', 'type'],
  template:
    '<button :type="type || \'button\'" :disabled="disabled">{{ label }}</button>',
};
const build = unitId =>
  mount(Panel, {
    props: { unitId, kind: 'asset' },
    global: {
      plugins: [
        createStore({
          getters: {
            'accounts/getAccount': () => () => ({ id: 1 }),
            'accounts/isFeatureEnabledonAccount': () => () => false,
            'globalConfig/isOnChatwootCloud': () => false,
            getCurrentRole: () => 'agent',
            getCurrentUser: () => ({ accounts: [{ id: 1, role: 'agent' }] }),
          },
        }),
        createI18n({
          legacy: false,
          locale: 'en',
          missingWarn: false,
          fallbackWarn: false,
        }),
      ],
      provide: { [routeLocationKey]: reactive({ params: { accountId: '1' } }) },
      stubs: {
        Button,
        Pagination: true,
        Lookup: true,
        State: true,
        ServiceDeskDialog: {
          props: ['open', 'title'],
          template:
            '<section v-if="open" role="dialog" :aria-label="title"><slot /></section>',
        },
      },
    },
  });
describe('Native resource UI uses persisted authorized readback', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mocks.session = {
      state: reactive({ status: 'ready', context: context() }),
    };
    mocks.list.mockResolvedValue(payload([]));
    mocks.categories.mockResolvedValue({
      account_id: '1',
      unit_id: '2',
      items: [],
    });
    mocks.read.mockResolvedValue({ resource: asset() });
    mocks.create.mockResolvedValue({
      applied: true,
      account_id: '1',
      resource: { id: '8' },
    });
  });
  it('does not pick a first unit or call the API without an explicit unit', async () => {
    const wrapper = build('');
    await flushPromises();
    expect(mocks.list).not.toHaveBeenCalled();
    expect(wrapper.find('form').exists()).toBe(false);
    wrapper.unmount();
  });
  it('provides pagination before the list and loads the next page', async () => {
    const firstPage = {
      ...payload([asset()]),
      meta: { page: 1, per_page: 20, total: 21 },
    };
    const lastAsset = { ...asset(), id: '9', name: 'Último ativo' };
    const lastPage = {
      ...payload([lastAsset]),
      meta: { page: 2, per_page: 20, total: 21 },
    };
    mocks.list.mockResolvedValueOnce(firstPage).mockResolvedValueOnce(lastPage);
    const wrapper = build('2');
    await flushPromises();

    const pagination = wrapper.getComponent({ name: 'Pagination' });
    expect(pagination.props('totalItems')).toBe(21);
    expect(pagination.element.nextElementSibling).toBe(
      wrapper.get('table').element.parentElement
    );

    pagination.vm.$emit('update:currentPage', 2);
    await flushPromises();
    expect(mocks.list).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ page: 2, per_page: 20 }),
      expect.any(AbortSignal)
    );
    expect(wrapper.get('table').text()).toContain(lastAsset.name);
    wrapper.unmount();
  });

  it('filters the paginated table by headline and by column while keeping the headline counts', async () => {
    const inventory = {
      physical_units: 3,
      by_status: { stock: 2 },
      total_value: '15',
    };
    const response = {
      ...payload([asset()]),
      inventory_summary: inventory,
      inventory_facets_summary: {
        total: 3,
        by_state: { active: 2, retired: 1 },
      },
    };
    mocks.list.mockResolvedValue(response);
    const wrapper = build('2');
    await flushPromises();
    await wrapper
      .findAll('button')
      .find(button => button.text().includes('ASSET_CATALOG.stock'))
      .trigger('click');
    await flushPromises();
    expect(mocks.list).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        resource_kind: 'asset',
        page: 1,
        inventory_facets: 'true',
        operational_status: 'stock',
      }),
      expect.any(AbortSignal)
    );
    const serial = wrapper.get('thead input[aria-label$=".serial"]');
    await serial.setValue('000009');
    await serial.trigger('keydown.enter');
    await flushPromises();
    expect(mocks.list).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        page: 1,
        operational_status: 'stock',
        serial: '000009',
      }),
      expect.any(AbortSignal)
    );
    expect(wrapper.text()).toContain('Router LAB');
    wrapper.unmount();
  });

  it('opens asset details and editing as separate dialogs', async () => {
    mocks.list.mockResolvedValue(payload([asset()]));
    const wrapper = build('2');
    await flushPromises();
    expect(wrapper.find('[role="dialog"]').exists()).toBe(false);

    await wrapper.get('tbody button').trigger('click');
    const detail = wrapper.get('[role="dialog"]');
    expect(detail.attributes('aria-label')).toBe('Router LAB');
    await detail
      .findAll('button')
      .find(button => button.text().endsWith('.edit'))
      .trigger('click');

    expect(wrapper.findAll('[role="dialog"]')).toHaveLength(1);
    expect(
      wrapper.get('[role="dialog"] input[name="asset-name"]').element.value
    ).toBe('Router LAB');
    expect(wrapper.get('[role="dialog"]').attributes('aria-label')).toContain(
      '.edit'
    );
    wrapper.unmount();
  });

  it('opens a new asset in a dialog and lets the operator clear combined filters', async () => {
    const wrapper = build('2');
    await flushPromises();
    const serial = '000123456789';
    await wrapper.get('form input[maxlength="200"]').setValue(serial);
    await wrapper.get('form input[type="date"]').setValue('2026-01-01');
    await wrapper.get('form').trigger('submit');
    await flushPromises();
    expect(wrapper.text()).toContain(serial);
    expect(mocks.list).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        query: serial,
        purchase_from: '2026-01-01',
      }),
      expect.any(AbortSignal)
    );

    await wrapper
      .findAll('button')
      .find(button => button.text().includes('clear_filters'))
      .trigger('click');
    await flushPromises();
    expect(mocks.list.mock.calls.at(-1)[1]).not.toHaveProperty('purchase_from');
    expect(mocks.list.mock.calls.at(-1)[1]).not.toHaveProperty('query');

    await wrapper
      .findAll('button')
      .find(button => button.text().includes('new_asset'))
      .trigger('click');
    expect(wrapper.get('[role="dialog"]').attributes('aria-label')).toContain(
      'new_asset'
    );
    expect(
      wrapper.get('[role="dialog"]').find('input[name="asset-name"]').exists()
    ).toBe(true);
    wrapper.unmount();
  });

  it('verifies a saved asset using GET before closing the edit form', async () => {
    const wrapper = build('2');
    await flushPromises();
    await wrapper
      .findAll('button')
      .find(button => button.text().includes('new_asset'))
      .trigger('click');
    await wrapper.get('input[name="asset-name"]').setValue('Router LAB');
    await wrapper.findAll('form')[1].trigger('submit');
    await flushPromises();
    expect(mocks.create).toHaveBeenCalledWith(
      '1',
      '2',
      expect.objectContaining({ name: 'Router LAB', resource_kind: 'asset' }),
      expect.any(String),
      expect.any(AbortSignal)
    );
    expect(mocks.read).toHaveBeenCalledWith('1', '8', expect.any(AbortSignal));
    expect(wrapper.find('input[required]').exists()).toBe(false);
    wrapper.unmount();
  });
  it('discards in-flight records and editing state after unit permission revocation', async () => {
    let resolve;
    mocks.list.mockReturnValue(
      new Promise(done => {
        resolve = done;
      })
    );
    const wrapper = build('2');
    await flushPromises();
    mocks.session.state.context = { ...context(), units: [] };
    await flushPromises();
    resolve(payload([asset()]));
    await flushPromises();
    expect(wrapper.text()).not.toContain('Router LAB');
    expect(wrapper.find('input[required]').exists()).toBe(false);
    wrapper.unmount();
  });
});
