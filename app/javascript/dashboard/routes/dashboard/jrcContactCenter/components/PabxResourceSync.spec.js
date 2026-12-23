import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import PabxCatalog from './PabxCatalog.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { pabxEntries: vi.fn(), syncPabxEntries: vi.fn() },
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);
const units = [
  { id: 4, name: 'North' },
  { id: 5, name: 'South' },
];
const change = { id: '2', name: 'Synthetic', status: 'new', revision: 'v1' };
const result = (params = {}) => ({
  data: {
    account_id: 1,
    state: 'ok',
    units,
    unit_id: params.unit_id,
    items: params.page
      ? [change, { id: '3', name: 'Existing', status: 'same' }]
      : [],
    pages: 1,
    missing: [],
    observed_at: '2026-12-23T10:00:00Z',
  },
});
beforeEach(() => {
  vi.resetAllMocks();
  API.pabxEntries.mockImplementation((account, resource, params) =>
    Promise.resolve(result(params))
  );
  API.syncPabxEntries.mockResolvedValue({
    data: {
      state: 'saved',
      account_id: 1,
      unit_id: 4,
      count: 1,
      provider_applied: false,
    },
  });
});
async function open(resource) {
  const view = mount(PabxCatalog, {
    props: { accountId: 1, canAdminister: true },
  });
  await view.get(`[data-resource="${resource}"]`).trigger('click');
  await flushPromises();
  expect(view.get('[data-review]').attributes('disabled')).toBeDefined();
  await view.get('[data-sync-unit]').setValue('4');
  await flushPromises();
  return view;
}
async function choose(view) {
  await view.get('[data-review]').trigger('click');
  await flushPromises();
  await view.get('[data-select-page]').setValue(true);
  await view.get('[data-sync]').trigger('click');
  expect(API.syncPabxEntries).not.toHaveBeenCalled();
}
describe('unit catalog', () => {
  it.each(['extensions', 'numbers', 'ivr', 'audio', 'hours'])(
    'reviews %s and sends only explicitly confirmed changes',
    async resource => {
      const view = await open(resource);
      await choose(view);
      await view.get('[data-confirm]').trigger('click');
      await flushPromises();
      expect(API.syncPabxEntries).toHaveBeenCalledWith(1, resource, {
        unit_id: 4,
        page: 1,
        items: [{ id: '2', revision: 'v1' }],
      });
      expect(view.text()).toContain('IMPORTED');
      expect(view.find('[data-confirm]').exists()).toBe(false);
    }
  );
  it('clears stale selections after a conflict', async () => {
    API.syncPabxEntries.mockRejectedValue({ response: { status: 409 } });
    const view = await open('audio');
    await choose(view);
    await view.get('[data-confirm]').trigger('click');
    await flushPromises();
    expect(view.text()).toContain('STALE');
    expect(view.text()).not.toContain('Synthetic');
    expect(API.syncPabxEntries).toHaveBeenCalledTimes(1);
  });
  it('ignores a late review after a unit change', async () => {
    const view = await open('ivr');
    let finish;
    API.pabxEntries.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    await view.get('[data-review]').trigger('click');
    await view.get('[data-sync-unit]').setValue('5');
    finish(result({ unit_id: 4, page: 1 }));
    await flushPromises();
    expect(view.text()).not.toContain('Synthetic');
    expect(view.find('[data-select-page]').exists()).toBe(false);
  });
  it('discards confirmations on role change', async () => {
    const view = await open('numbers');
    await choose(view);
    await view.setProps({ canAdminister: false });
    expect(view.find('[data-confirm]').exists()).toBe(false);
    expect(view.text()).not.toContain('Synthetic');
  });
});
