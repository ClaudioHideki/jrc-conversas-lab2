import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import PabxCatalog from './PabxCatalog.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { pabxCatalog: vi.fn(), importPabxQueue: vi.fn() },
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
enableAutoUnmount(afterEach);
const render = (canAdminister = true) =>
  mount(PabxCatalog, { props: { accountId: 1, canAdminister } });
const response = () => ({
  data: {
    account_id: '1',
    state: 'ok',
    observed_at: '2026-12-22T10:15:00Z',
    items: [
      { id: '10', name: 'Synthetic', revision: 'remote' },
      { id: '11', name: 'Connected', local: { name: 'Connected', unit: 'A' } },
    ],
    units: [
      { id: 4, name: 'A' },
      { id: 5, name: 'B' },
    ],
    available: [
      { id: 7, unit_id: 4, name: 'Sales', revision: 'local' },
      { id: 8, unit_id: 5, name: 'Other', revision: 'other' },
    ],
    missing: [],
  },
});
beforeEach(() => {
  vi.resetAllMocks();
  API.pabxCatalog.mockResolvedValue(response());
  API.importPabxQueue.mockResolvedValue({
    data: { state: 'saved', account_id: 1, provider_applied: false },
  });
});

describe('PABX catalog', () => {
  it('keeps the delegated hub manual and does not reassign linked rows', async () => {
    const page = render(false);
    expect(API.pabxCatalog).not.toHaveBeenCalled();
    expect(
      page.get('[data-resource="numbers"]').attributes('disabled')
    ).toBeDefined();
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    expect(page.findAll('[data-link]')).toHaveLength(1);
    expect(page.text()).toContain('Connected');
    expect(API.importPabxQueue).not.toHaveBeenCalled();
  });

  it('limits the dropdown to the selected unit and submits both revisions', async () => {
    const page = render();
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    await page.get('[data-link]').trigger('click');
    await page.get('[data-unit]').setValue('4');
    expect(page.get('[data-target]').text()).not.toContain('Other');
    await page.get('[data-target]').setValue('7');
    await page.get('form').trigger('submit');
    await flushPromises();
    expect(API.importPabxQueue).toHaveBeenCalledWith(1, {
      mode: 'link',
      unit_id: 4,
      queue_id: 7,
      remote_id: '10',
      revision: 'remote',
      local_revision: 'local',
    });
    expect(page.emitted('changed')).toHaveLength(1);
    expect(page.text()).not.toContain('Synthetic');
  });

  it('clears an obsolete review on conflict without retrying', async () => {
    API.importPabxQueue.mockRejectedValue({ response: { status: 409 } });
    const page = render();
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    await page.get('[data-link]').trigger('click');
    await page.get('[data-unit]').setValue('4');
    await page.get('[data-target]').setValue('new');
    await page.get('form').trigger('submit');
    await flushPromises();
    expect(page.get('[role="alert"]').text()).toContain('STALE');
    expect(page.find('form').exists()).toBe(false);
    expect(API.importPabxQueue).toHaveBeenCalledTimes(1);
  });

  it('discards late inventory after an account change and on revocation', async () => {
    let release;
    API.pabxCatalog.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          release = resolve;
        })
    );
    const page = render();
    expect(API.pabxCatalog).toHaveBeenCalledTimes(1);
    const signal = API.pabxCatalog.mock.calls[0][2];
    await page.setProps({ accountId: 2 });
    expect(signal.aborted).toBe(true);
    release(response());
    await flushPromises();
    expect(page.text()).not.toContain('Synthetic');
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    expect(page.get('[role="alert"]').text()).toContain('DENIED');
    await page.setProps({ accountId: 1 });
    await flushPromises();
    expect(page.text()).toContain('Synthetic');
    await page.setProps({ canAdminister: false });
    expect(page.text()).not.toContain('Synthetic');
  });
});

describe('automatic PABX queues', () => {
  it('shows a verified queue list on opening, without creating or linking', async () => {
    const page = mount(PabxCatalog, {
      props: { accountId: 1, canAdminister: false, fixedResource: 'queues' },
    });
    expect(page.text()).toContain('LOADING');
    await flushPromises();
    expect(API.pabxCatalog).toHaveBeenCalledTimes(1);
    expect(API.pabxCatalog).toHaveBeenCalledWith(
      1,
      'queues',
      expect.anything()
    );
    expect(page.get('[data-pabx-connected]').text()).toContain('READ_OK');
    expect(page.text()).toContain('Synthetic');
    await page.get('[data-link]').trigger('click');
    expect(API.importPabxQueue).not.toHaveBeenCalled();
  });

  it('replaces a successful result on a failed refresh and supports retry', async () => {
    const page = render();
    await flushPromises();
    expect(page.find('[data-pabx-connected]').exists()).toBe(true);
    API.pabxCatalog.mockRejectedValueOnce(new Error('private diagnostics'));
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    expect(page.text()).not.toContain('Synthetic');
    expect(page.text()).not.toContain('private diagnostics');
    expect(page.find('[data-pabx-connected]').exists()).toBe(false);
    expect(page.text()).toContain('UNAVAILABLE');
    await page.get('[data-consult]').trigger('click');
    await flushPromises();
    expect(page.find('[data-pabx-connected]').exists()).toBe(true);
  });
});

describe('reviewed queue batches', () => {
  async function startBatch() {
    const snapshot = response();
    snapshot.data.items[0].number = '6001';
    snapshot.data.items[0].technical_name = '71';
    snapshot.data.items.push({ id: '12', name: 'Sales', revision: 'r2' });
    API.pabxCatalog.mockResolvedValueOnce(snapshot);
    const page = render();
    await flushPromises();
    await page.get('[data-batch-open]').trigger('click');
    await page.get('[data-batch-unit]').setValue('4');
    await page.get('[data-batch-all]').setValue(true);
    return page;
  }

  it('reviews only pending queues, proposes exact matches and submits once before refreshing', async () => {
    const page = await startBatch();
    expect(page.findAll('[data-batch-id]')).toHaveLength(2);
    expect(page.get('[data-batch-target="12"]').element.value).toBe('7');
    expect(page.get('[data-batch-target="10"]').element.value).toBe('new');
    expect(page.get('[data-queue-batch]').text()).not.toContain('Other');
    await page.get('form').trigger('submit');
    expect(API.importPabxQueue).not.toHaveBeenCalled();
    expect(page.text()).toContain('BATCH_CHECK');
    API.importPabxQueue.mockResolvedValueOnce({
      data: {
        state: 'saved',
        account_id: 1,
        provider_applied: false,
        unit_id: 4,
        count: 2,
      },
    });
    await page.get('form').trigger('submit');
    await flushPromises();
    expect(API.importPabxQueue).toHaveBeenCalledTimes(1);
    expect(API.importPabxQueue).toHaveBeenCalledWith(1, {
      unit_id: 4,
      items: [
        { remote_id: '10', mode: 'create', revision: 'remote' },
        {
          remote_id: '12',
          mode: 'link',
          revision: 'r2',
          queue_id: 7,
          local_revision: 'local',
        },
      ],
    });
    expect(API.pabxCatalog).toHaveBeenCalledTimes(2);
    expect(page.text()).toContain('BATCH_DONE');
    expect(page.emitted('changed')).toHaveLength(1);
  });

  it('prevents duplicate targets, isolates units and cancels the batch on filter changes', async () => {
    const page = await startBatch();
    await page.get('[data-batch-target="10"]').setValue('7');
    expect(page.text()).toContain('BATCH_INVALID');
    await page.get('form').trigger('submit');
    expect(page.text()).not.toContain('BATCH_CHECK');
    await page.get('[data-batch-unit]').setValue('5');
    expect(page.find('[data-batch-target]').exists()).toBe(false);
    await page.get('input[type="search"]').setValue('6001');
    expect(page.find('[data-queue-batch]').exists()).toBe(false);
    expect(page.findAll('[data-remote-id]')).toHaveLength(1);
    await page.get('input[type="search"]').setValue('71');
    expect(page.get('[data-remote-id]').attributes('data-remote-id')).toBe(
      '10'
    );
    expect(API.importPabxQueue).not.toHaveBeenCalled();
  });

  it('discards the stale selection without retrying or claiming success', async () => {
    const page = await startBatch();
    API.importPabxQueue.mockRejectedValueOnce({ response: { status: 409 } });
    await page.get('form').trigger('submit');
    await page.get('form').trigger('submit');
    await flushPromises();
    expect(page.text()).toContain('STALE');
    expect(page.find('[data-queue-batch]').exists()).toBe(false);
    expect(page.emitted('changed')).toBeUndefined();
    expect(API.importPabxQueue).toHaveBeenCalledTimes(1);
  });
});
