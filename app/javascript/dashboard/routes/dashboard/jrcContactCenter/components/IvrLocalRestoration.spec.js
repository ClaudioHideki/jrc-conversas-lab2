import { afterEach, beforeEach, expect, it, vi } from 'vitest';
import { flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import { createI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import locale from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import Component from './IvrLocalRestoration.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    configurationRecord: vi.fn(),
    ivrVersion: vi.fn(),
    restoreLocalIvrVersion: vi.fn(),
  },
}));
const user = ref(null);
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => user,
}));
const Button = {
  props: ['label', 'disabled'],
  template: '<button :disabled="disabled">{{ label }}</button>',
};
const graph = id => ({
  schema_version: 1,
  start: id,
  nodes: [{ id, type: 'end' }],
});
const version = (revision, name, hash) => ({
  id: '5',
  unit_id: '7',
  revision,
  name,
  definition: graph(name),
  integrity_sha256: hash.repeat(64),
  status: 'draft',
  local_only: true,
  provider_applied: false,
});
const data = item => ({ data: { account_id: '1', item } });
const deferred = () => {
  let resolve;
  let reject;
  const promise = new Promise((done, fail) => {
    resolve = done;
    reject = fail;
  });
  return { promise, resolve, reject };
};
let wrapper;
const render = () => {
  wrapper = mount(Component, {
    props: { accountId: '1', draftId: '5', sourceRevision: 1 },
    global: {
      plugins: [
        createI18n({
          legacy: false,
          locale: 'en',
          messages: { en: locale },
        }),
      ],
      stubs: { Button },
    },
  });
  return wrapper;
};
const receipt = (payload, replayed = false) => ({
  status: replayed ? 200 : 201,
  data: {
    account_id: '1',
    item: version(3, 'source', 'c'),
    latest_revision: 3,
    replayed,
    local_restoration: {
      schema_version: 1,
      local_only: true,
      provider_applied: false,
      source_version_id: '101',
      source_revision: payload.source_revision,
      source_sha256: payload.source_sha256,
      base_revision: payload.expected_revision,
      request_id: payload.request_id,
      justification: payload.justification,
    },
  },
});
const review = async () => {
  await flushPromises();
  await wrapper
    .get('[data-ivr-restore-reason]')
    .setValue('SYNTHETIC reviewed local purpose');
  await wrapper.get('[data-ivr-restore-confirm]').setValue(true);
};
beforeEach(() => {
  vi.resetAllMocks();
  user.value = {
    id: 9,
    accounts: [
      { id: 1, role: 'agent', permissions: ['jrc_contact_center_configure'] },
    ],
  };
  API.configurationRecord.mockResolvedValue(data(version(2, 'current', 'b')));
  API.ivrVersion.mockResolvedValue(data(version(1, 'source', 'a')));
  API.restoreLocalIvrVersion.mockImplementation((account, id, body) =>
    Promise.resolve(receipt(body))
  );
});
afterEach(() => {
  wrapper?.unmount();
  wrapper = null;
});

it('loads only authorized complete versions and requires reason plus explicit review before a native write', async () => {
  render();
  await flushPromises();
  expect(wrapper.text()).toContain('current');
  expect(wrapper.text()).toContain('source');
  expect(API.restoreLocalIvrVersion).not.toHaveBeenCalled();
  expect(wrapper.get('[data-ivr-restore-save]').element.disabled).toBe(true);
  await wrapper
    .get('[data-ivr-restore-reason]')
    .setValue('SYNTHETIC reviewed local purpose');
  expect(wrapper.get('[data-ivr-restore-save]').element.disabled).toBe(true);
  await wrapper.get('[data-ivr-restore-confirm]').setValue(true);
  await wrapper.get('[data-ivr-restore-save]').trigger('click');
  await flushPromises();
  expect(API.restoreLocalIvrVersion).toHaveBeenCalledTimes(1);
  expect(wrapper.emitted('restored')[0][0].item).toMatchObject({
    revision: 3,
    local_only: true,
    provider_applied: false,
  });
});

it('does not duplicate an in-flight write or overwrite the reviewed nonce', async () => {
  const pending = deferred();
  API.restoreLocalIvrVersion.mockReturnValue(pending.promise);
  render();
  await review();
  await wrapper.get('[data-ivr-restore-save]').trigger('click');
  await wrapper.get('[data-ivr-restore-save]').trigger('click');
  expect(API.restoreLocalIvrVersion).toHaveBeenCalledTimes(1);
  expect(wrapper.get('[data-ivr-restore-save]').element.disabled).toBe(true);
  const body = API.restoreLocalIvrVersion.mock.calls[0][2];
  pending.resolve(receipt(body));
  await flushPromises();
  expect(wrapper.emitted('restored')).toHaveLength(1);
});

it('preserves the frozen reviewed input after an uncertain response and rechecks only the same receipt explicitly', async () => {
  API.restoreLocalIvrVersion.mockRejectedValueOnce(
    new Error('SYNTHETIC interrupted response')
  );
  render();
  await review();
  await wrapper.get('[data-ivr-restore-save]').trigger('click');
  await flushPromises();
  const before = structuredClone(API.restoreLocalIvrVersion.mock.calls[0][2]);
  expect(wrapper.get('[data-ivr-restore-reason]').element.value).toBe(
    before.justification
  );
  expect(wrapper.get('[data-ivr-restore-reason]').element.disabled).toBe(true);
  expect(API.restoreLocalIvrVersion).toHaveBeenCalledTimes(1);
  API.restoreLocalIvrVersion.mockImplementation((account, id, body) =>
    Promise.resolve(receipt(body, true))
  );
  await wrapper.get('[data-ivr-restore-retry]').trigger('click');
  await flushPromises();
  expect(API.restoreLocalIvrVersion.mock.calls[1][2]).toEqual(before);
  expect(wrapper.emitted('restored')[0][0].replayed).toBe(true);
});

it('clears stale comparison and confirmation after conflict without automatically starting another operation', async () => {
  API.restoreLocalIvrVersion.mockRejectedValue({ response: { status: 409 } });
  render();
  await review();
  await wrapper.get('[data-ivr-restore-save]').trigger('click');
  await flushPromises();
  expect(wrapper.find('[data-ivr-restore-reason]').exists()).toBe(false);
  expect(wrapper.text()).not.toContain('"start"');
  expect(API.restoreLocalIvrVersion).toHaveBeenCalledTimes(1);
  expect(wrapper.emitted('restored')).toBeUndefined();
});

it('does not show a foreign account response as an authorized comparison', async () => {
  API.ivrVersion.mockResolvedValue({
    data: { account_id: '2', item: version(1, 'PRIVATE foreign graph', 'a') },
  });
  render();
  await flushPromises();
  expect(wrapper.text()).not.toContain('PRIVATE foreign graph');
  expect(wrapper.find('[data-ivr-restore-reason]').exists()).toBe(false);
  expect(API.restoreLocalIvrVersion).not.toHaveBeenCalled();
});

it('withdraws source data after the current profile changes and ignores the old pending response', async () => {
  const delayed = deferred();
  API.ivrVersion.mockReturnValueOnce(delayed.promise);
  render();
  await flushPromises();
  API.configurationRecord.mockRejectedValue({ response: { status: 403 } });
  API.ivrVersion.mockRejectedValue({ response: { status: 403 } });
  user.value = { id: 9, accounts: [{ id: 1, role: 'agent', permissions: [] }] };
  await flushPromises();
  delayed.resolve(data(version(1, 'PRIVATE old profile source', 'a')));
  await flushPromises();
  expect(wrapper.text()).not.toContain('PRIVATE old profile source');
  expect(wrapper.find('[data-ivr-restore-reason]').exists()).toBe(false);
  expect(API.restoreLocalIvrVersion).not.toHaveBeenCalled();
});

it('does not accept a receipt with an unconfirmed provider state or mismatched source', async () => {
  API.restoreLocalIvrVersion.mockImplementation((account, id, body) => {
    const response = receipt(body);
    response.data.local_restoration.provider_applied = true;
    return Promise.resolve(response);
  });
  render();
  await review();
  await wrapper.get('[data-ivr-restore-save]').trigger('click');
  await flushPromises();
  expect(wrapper.emitted('restored')).toBeUndefined();
  expect(wrapper.find('[data-ivr-restore-retry]').exists()).toBe(true);
  expect(API.restoreLocalIvrVersion).toHaveBeenCalledTimes(1);
});
