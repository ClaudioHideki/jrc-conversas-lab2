import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import PabxCatalog from './PabxCatalog.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    pabxCatalog: vi.fn(),
    pabxEntries: vi.fn(),
    syncPabxEntries: vi.fn(),
  },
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
    API.pabxEntries.mockResolvedValueOnce({
      data: { ...result({ unit_id: 5, page: 1 }).data, items: [] },
    });
    await view.get('[data-sync-unit]').setValue('5');
    expect(API.pabxEntries.mock.calls.at(-2)[3].aborted).toBe(true);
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

const card = (fixedResource, activeUnit = null) =>
  mount(PabxCatalog, {
    props: { accountId: 1, canAdminister: true, fixedResource, activeUnit },
  });

describe('automatic unit review', () => {
  it.each(['numbers', 'ivr', 'extensions', 'audio', 'hours'])(
    'consults only the open %s card and keeps selection manual',
    async resource => {
      const routed = ['numbers', 'ivr'].includes(resource);
      if (!routed) {
        API.pabxEntries.mockResolvedValueOnce({
          data: { ...result().data, units: [units[0]] },
        });
      }
      const page = card(resource, routed ? units[0] : null);
      await flushPromises();
      expect(API.pabxCatalog).not.toHaveBeenCalled();
      expect(API.pabxEntries).toHaveBeenCalledTimes(routed ? 1 : 2);
      expect(API.pabxEntries).toHaveBeenLastCalledWith(
        1,
        resource,
        { unit_id: 4, page: 1 },
        expect.anything()
      );
      expect(page.get('[data-pabx-connected]').text()).toContain('READ_OK');
      expect(page.text()).toContain('Synthetic');
      expect(page.get('[data-select-page]').element.checked).toBe(false);
      expect(API.syncPabxEntries).not.toHaveBeenCalled();
      await page.get('[data-local-list]').trigger('click');
      await flushPromises();
      expect(page.find('[data-pabx-connected]').exists()).toBe(false);
      expect(page.text()).toContain('LOCAL_EMPTY');
    }
  );

  it('never guesses a unit and clears prior data on a scope change', async () => {
    const page = card('extensions');
    await flushPromises();
    expect(API.pabxEntries).toHaveBeenCalledTimes(1);
    expect(page.find('[data-pabx-connected]').exists()).toBe(false);
    await page.get('[data-sync-unit]').setValue('4');
    await flushPromises();
    expect(page.text()).toContain('Synthetic');
    API.pabxEntries.mockResolvedValueOnce(result({ unit_id: 4, page: 1 }));
    await page.get('[data-sync-unit]').setValue('5');
    await flushPromises();
    expect(page.text()).toContain('DENIED');
    expect(page.text()).not.toContain('Synthetic');
    expect(page.find('[data-pabx-connected]').exists()).toBe(false);
  });

  it.each(['disabled', 'unconfigured', 'mismatch', 'invalid', 'unavailable'])(
    'reports %s without claiming a connection or disclosing response details',
    async state => {
      API.pabxEntries.mockResolvedValueOnce({
        data: { account_id: 1, state, detail: 'private data' },
      });
      const page = card('numbers', units[0]);
      await flushPromises();
      expect(page.get('[role="alert"]').text()).toContain(state.toUpperCase());
      expect(page.text()).not.toContain('private data');
      expect(page.find('[data-pabx-connected]').exists()).toBe(false);
      expect(API.syncPabxEntries).not.toHaveBeenCalled();
    }
  );

  it('distinguishes an empty response from an unavailable provider', async () => {
    API.pabxEntries.mockResolvedValueOnce({
      data: { ...result({ unit_id: 4, page: 1 }).data, items: [], pages: 0 },
    });
    const page = card('ivr', units[0]);
    await flushPromises();
    expect(page.get('[data-pabx-connected]').text()).toContain('READ_OK');
    expect(page.text()).toContain('CATALOG.EMPTY');
    expect(page.find('[data-sync]').exists()).toBe(false);
  });

  it('keeps page navigation scoped and selection tied to the current revision', async () => {
    API.pabxEntries.mockResolvedValueOnce({
      data: { ...result({ unit_id: 4, page: 1 }).data, pages: 2 },
    });
    const page = card('numbers', units[0]);
    await flushPromises();
    const next = page
      .findAll('button')
      .find(button => button.text().endsWith('.NEXT'));
    await page.get('[data-select-page]').setValue(true);
    expect(next.attributes('disabled')).toBeDefined();
    await page.get('[data-select-page]').setValue(false);
    await next.trigger('click');
    await flushPromises();
    expect(API.pabxEntries).toHaveBeenLastCalledWith(
      1,
      'numbers',
      { unit_id: 4, page: 2 },
      expect.anything()
    );
    expect(API.syncPabxEntries).not.toHaveBeenCalled();
  });

  it('never reuses a timestamp from a prior review or a local response', async () => {
    const page = card('ivr', units[0]);
    await flushPromises();
    expect(page.find('[data-pabx-connected]').exists()).toBe(true);
    API.pabxEntries.mockResolvedValueOnce({
      data: { ...result({ unit_id: 5, page: 1 }).data, observed_at: null },
    });
    await page.setProps({ activeUnit: units[1] });
    await flushPromises();
    expect(page.text()).toContain('INVALID');
    expect(page.find('[data-pabx-connected]').exists()).toBe(false);
    expect(page.text()).not.toContain('Synthetic');
  });

  it('cancels an unfinished review when leaving the card', async () => {
    let finish;
    API.pabxEntries.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const page = card('numbers', units[0]);
    const signal = API.pabxEntries.mock.calls[0][3];
    expect(page.text()).toContain('LOADING');
    await page.setProps({ canAdminister: false });
    expect(signal.aborted).toBe(true);
    finish(result({ unit_id: 4, page: 1 }));
    await flushPromises();
    expect(page.find('[data-pabx-connected]').exists()).toBe(false);
    expect(page.text()).not.toContain('Synthetic');
  });
});

it('separates schedules and groups from an empty shift list and filters by name or id', async () => {
  API.pabxEntries.mockImplementation((_account, _resource, params) => {
    const { data } = result(params);
    data.items = [];
    data.directories = {
      times: {
        state: 'ok',
        items: [{ id: '4', name: 'Comércio', configured: true }],
      },
      custom_groups: {
        state: 'ok',
        items: [{ id: '4', name: 'Plantão', configured: false }],
      },
    };
    return Promise.resolve({ data });
  });
  const page = await open('hours');
  expect(page.text()).toContain('ROUTE_SHIFTS');
  expect(page.get('[data-directory="times"]').text()).toContain('ROUTE_OK');
  expect(page.get('[data-directory="custom_groups"]').text()).toContain(
    'ROUTE_PENDING'
  );
  await page.get('[data-route-filter]').setValue('plantao');
  expect(page.text()).toContain('Plantão');
  expect(page.text()).not.toContain('Comércio');
  expect(API.syncPabxEntries).not.toHaveBeenCalled();
});

it('identifies complete DIDs and explains routes without guessing a missing schedule', async () => {
  API.pabxEntries.mockImplementation((_account, _resource, params) => {
    const { data } = result(params);
    data.items = [
      { ...change, name: '08000001234', via: 'T', unconfirmed: true },
      {
        id: '3',
        name: '+551100001234',
        route_kind: 'T',
        route_name: 'Comercial',
        status: 'changed',
        local: { name: '08000005678', via: 'P' },
      },
      { id: '4', name: '40040000', via: 'unknown-code', status: 'same' },
      { id: '5', name: '40041111', via: 'Q', route_kind: 'T', status: 'same' },
    ];
    return Promise.resolve({ data });
  });
  const view = await open('numbers');
  const rows = view.findAll('[data-did]');
  expect(rows[0].text()).toContain('08000001234');
  expect(rows[0].get('[data-did-route]').text()).toBe(
    'JRC_CONTACT_CENTER.NUMBER_DESK.hours'
  );
  expect(rows[1].text()).toContain('+551100001234');
  expect(rows[1].text()).toContain('hours · Comercial');
  expect(view.text()).toContain('NUMBER_DESK.custom');
  expect(rows[2].text()).toContain('NO_ROUTE');
  expect(rows[3].text()).toContain('NO_ROUTE');
  expect(view.text()).not.toContain('unknown-code');
  await choose(view);
  await view.get('[data-confirm]').trigger('click');
  await flushPromises();
  expect(API.syncPabxEntries).toHaveBeenCalledWith(1, 'numbers', {
    unit_id: 4,
    page: 1,
    items: [{ id: '2', revision: 'v1' }],
  });
});
