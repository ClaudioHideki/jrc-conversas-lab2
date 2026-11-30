import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import API, {
  recordingInternalPath,
} from '../helpers/recordingInternalShareApi';
import RecordingInternalShare from './RecordingInternalShare.vue';

const mocks = vi.hoisted(() => ({ user: null }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.user,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('../helpers/recordingInternalShareApi', async original => ({
  ...(await original()),
  default: { prepare: vi.fn() },
}));
enableAutoUnmount(afterEach);
const request = '11111111-1111-4111-8111-111111111111';
const receipt = () => ({
  data: {
    contract_version: 1,
    account_id: '1',
    recording_id: '11',
    call_session_id: '7',
    request_id: request,
    audit_id: '30',
    path: recordingInternalPath('1', '11', '7'),
  },
});
const fixture = (props = {}) =>
  mount(RecordingInternalShare, {
    props: {
      accountId: '1',
      recordingId: '11',
      callSessionId: '7',
      authorized: true,
      ...props,
    },
  });
const prepare = async wrapper => {
  await wrapper.get('[data-recording-share-prepare]').trigger('click');
  await flushPromises();
};

beforeEach(() => {
  vi.clearAllMocks();
  mocks.user = ref({
    id: 8,
    accounts: [
      {
        id: 1,
        role: 'agent',
        permissions: ['jrc_contact_center_recordings_share'],
      },
    ],
  });
  API.prepare.mockResolvedValue(receipt());
  vi.stubGlobal('crypto', { randomUUID: vi.fn(() => request) });
  vi.stubGlobal('navigator', {
    clipboard: { writeText: vi.fn().mockResolvedValue(undefined) },
  });
});
afterEach(() => vi.unstubAllGlobals());

describe('audited internal recording link preparation', () => {
  it('does not prepare or copy automatically and exposes the audited path only after explicit preparation', async () => {
    const wrapper = fixture();
    expect(API.prepare).not.toHaveBeenCalled();
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
    await prepare(wrapper);
    expect(API.prepare).toHaveBeenCalledExactlyOnceWith(
      '1',
      '11',
      '7',
      request
    );
    expect(wrapper.get('[data-recording-share-link]').element.value).toBe(
      `${window.location.origin}${receipt().data.path}`
    );
    expect(wrapper.text()).toContain('RECORDING_INTERNAL_SHARE.PREPARED');
    expect(navigator.clipboard.writeText).not.toHaveBeenCalled();
  });
  it('copies only on request and reports copying without claiming delivery', async () => {
    const wrapper = fixture();
    await prepare(wrapper);
    await wrapper.get('[data-recording-share-copy]').trigger('click');
    await flushPromises();
    expect(navigator.clipboard.writeText).toHaveBeenCalledExactlyOnceWith(
      `${window.location.origin}${receipt().data.path}`
    );
    expect(wrapper.text()).toContain('RECORDING_INTERNAL_SHARE.COPIED');
    expect(API.prepare).toHaveBeenCalledTimes(1);
  });
  it('preserves a selectable link when Clipboard fails without reporting copied or preparing another audit', async () => {
    navigator.clipboard.writeText.mockRejectedValueOnce(
      new Error('SYNTHETIC clipboard unavailable')
    );
    const wrapper = fixture();
    await prepare(wrapper);
    await wrapper.get('[data-recording-share-copy]').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('RECORDING_INTERNAL_SHARE.COPY_FAILED');
    expect(wrapper.text()).not.toContain('RECORDING_INTERNAL_SHARE.COPIED');
    expect(wrapper.get('[data-recording-share-link]').element.readOnly).toBe(
      true
    );
    expect(
      wrapper.get('[data-recording-share-link]').element.selectionStart
    ).toBe(0);
    expect(API.prepare).toHaveBeenCalledTimes(1);
  });
  it('requires the independent capability and removes an already prepared link on revocation', async () => {
    const wrapper = fixture({ authorized: false });
    expect(wrapper.find('[data-recording-internal-share]').exists()).toBe(
      false
    );
    await wrapper.setProps({ authorized: true });
    await prepare(wrapper);
    await wrapper.setProps({ authorized: false });
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
    expect(navigator.clipboard.writeText).not.toHaveBeenCalled();
  });
  it('reuses the same request identity on an explicit retry after an uncertain result', async () => {
    API.prepare.mockRejectedValueOnce({ response: { status: 503 } });
    const wrapper = fixture();
    await prepare(wrapper);
    expect(wrapper.text()).toContain('RECORDING_INTERNAL_SHARE.UNCERTAIN');
    expect(API.prepare).toHaveBeenCalledTimes(1);
    await prepare(wrapper);
    expect(API.prepare).toHaveBeenLastCalledWith('1', '11', '7', request);
    expect(crypto.randomUUID).toHaveBeenCalledTimes(1);
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(true);
  });
  it('blocks repeated clicks while an audited request is pending', async () => {
    let resolve;
    API.prepare.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture();
    await wrapper.get('[data-recording-share-prepare]').trigger('click');
    await wrapper.get('[data-recording-share-prepare]').trigger('click');
    expect(API.prepare).toHaveBeenCalledTimes(1);
    resolve(receipt());
    await flushPromises();
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(true);
  });
  it('rejects a provider URL or mismatched response instead of offering it to copy', async () => {
    API.prepare.mockResolvedValueOnce({
      data: { ...receipt().data, path: 'https://example.test/media.wav' },
    });
    const wrapper = fixture();
    await prepare(wrapper);
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('example.test');
    expect(navigator.clipboard.writeText).not.toHaveBeenCalled();
  });
  it.each([401, 403, 404])(
    'withdraws the link and notifies the parent on denied scope %s',
    async status => {
      API.prepare.mockRejectedValueOnce({ response: { status } });
      const wrapper = fixture();
      await prepare(wrapper);
      expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
      expect(wrapper.emitted('denied')).toHaveLength(1);
    }
  );
  it('requires reopening after a conflicting call or request rather than silently creating another intent', async () => {
    API.prepare.mockRejectedValueOnce({ response: { status: 409 } });
    const wrapper = fixture();
    await prepare(wrapper);
    expect(wrapper.text()).toContain('RECORDING_INTERNAL_SHARE.CONFLICT');
    expect(wrapper.get('[data-recording-share-prepare]').element.disabled).toBe(
      true
    );
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
  });
  it('ignores a pending preparation after the account, recording or actor changes', async () => {
    let resolve;
    API.prepare.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture();
    await wrapper.get('[data-recording-share-prepare]').trigger('click');
    mocks.user.value = {
      id: 9,
      accounts: [{ id: 1, role: 'agent', permissions: [] }],
    };
    await wrapper.setProps({ recordingId: '12', callSessionId: '8' });
    resolve(receipt());
    await flushPromises();
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain('RECORDING_INTERNAL_SHARE.PREPARED');
  });
  it('does not report a stale clipboard completion after a scope change', async () => {
    let resolve;
    navigator.clipboard.writeText.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture();
    await prepare(wrapper);
    await wrapper.get('[data-recording-share-copy]').trigger('click');
    await wrapper.setProps({ accountId: '2' });
    resolve();
    await flushPromises();
    expect(wrapper.text()).not.toContain('RECORDING_INTERNAL_SHARE.COPIED');
    expect(wrapper.find('[data-recording-share-link]').exists()).toBe(false);
  });
});
