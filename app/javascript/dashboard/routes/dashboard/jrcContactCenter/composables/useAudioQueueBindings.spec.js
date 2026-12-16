import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h, ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import { useAudioQueueBindings } from './useAudioQueueBindings';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: Object.fromEntries(
    [
      'audioQueueUsages',
      'queues',
      'audioVersions',
      'queueAudioBinding',
      'saveQueueAudioBinding',
    ].map(name => [name, vi.fn()])
  ),
}));
const sha = 'f'.repeat(64);
const meta = { page: 1, pages: 1, total: 1 };
const nativeVersion = () => ({
  id: '51',
  audio_asset_id: '44',
  unit_id: '7',
  number: 1,
  sha256: sha,
  file_name: 'SYNTHETIC.wav',
  technical_verification: { ready: true },
});
const target = (binding = null) => ({
  queue_id: '91',
  queue_name: 'SYNTHETIC authorized queue',
  unit_id: '7',
  queue_revision: 'a'.repeat(64),
  binding,
  local_only: true,
  provider_applied: false,
});
const received = body => ({
  data: {
    account_id: '1',
    item: {
      ...target(),
      queue_revision: 'b'.repeat(64),
      binding: {
        ...body,
        id: body.idempotency_key,
        audio_reference: body.audio_reference && {
          ...body.audio_reference,
          inspection_id: '61',
        },
      },
    },
  },
});
let wrappers;
let counter;
const fixture = async () => {
  const props = {
    accountId: ref('1'),
    unitId: ref('7'),
    assetId: ref('44'),
    contextKey: ref('SYNTHETIC current authority'),
    canManage: ref(true),
    onDenied: vi.fn(),
  };
  let model;
  wrappers.push(
    mount(
      defineComponent({
        setup() {
          model = useAudioQueueBindings(props);
          return () => h('div');
        },
      })
    )
  );
  await flushPromises();
  return {
    model,
    ...props,
    select: async (reviewed = true) => {
      await model.chooseQueue('91');
      model.versionId.value = '51';
      model.review(reviewed);
    },
  };
};
beforeEach(() => {
  wrappers = [];
  counter = 0;
  vi.resetAllMocks();
  vi.stubGlobal('crypto', {
    randomUUID: () => {
      counter += 1;
      return '00000000-0000-4000-8000-' + String(counter).padStart(12, '0');
    },
  });
  API.audioQueueUsages.mockResolvedValue({
    data: {
      account_id: '1',
      audio_asset_id: '44',
      unit_id: '7',
      coverage: 'current_local_queue_bindings_only',
      provider_configuration_verified: false,
      items: [],
      meta: { page: 1, pages: 0, total: 0 },
    },
  });
  API.queues.mockResolvedValue({
    data: {
      account_id: '1',
      items: [{ id: 91, name: 'SYNTHETIC queue', unit_id: 7 }],
      meta,
    },
  });
  API.audioVersions.mockResolvedValue({
    data: { account_id: '1', items: [nativeVersion()], meta },
  });
  API.queueAudioBinding.mockResolvedValue({
    data: { account_id: '1', item: target() },
  });
  API.saveQueueAudioBinding.mockImplementation(
    async (_account, _id, _unit, body) => received(body)
  );
});
afterEach(async () => {
  wrappers.forEach(wrapper => wrapper.unmount());
  await flushPromises();
  vi.unstubAllGlobals();
});

describe('local queue audio review uses the existing scoped catalog (synthetic client lifecycle)', () => {
  it('loads scoped native metadata without selecting or writing a default binding', async () => {
    const { model } = await fixture();
    expect(API.queues).toHaveBeenCalledWith('1', {
      unit_id: '7',
      q: '',
      page: 1,
      per_page: 20,
    });
    expect(API.audioVersions).toHaveBeenCalledWith('1', '44', {
      page: 1,
      per_page: 20,
    });
    expect(model.target.value).toBeNull();
    expect(model.canLink.value).toBe(false);
    expect(API.saveQueueAudioBinding).not.toHaveBeenCalled();
  });

  it('requires a selected queue, a verified exact version and explicit fresh review', async () => {
    const state = await fixture();
    await state.select(false);
    expect(state.model.canLink.value).toBe(false);
    state.model.review(true);
    expect(state.model.canLink.value).toBe(true);
    state.model.versionId.value = '999';
    expect(state.model.canLink.value).toBe(false);
    await state.model.submit('linked');
    expect(API.saveQueueAudioBinding).not.toHaveBeenCalled();
  });

  it('does not enable an unverified file version or confer readiness locally', async () => {
    const unverified = nativeVersion();
    unverified.technical_verification.ready = false;
    API.audioVersions.mockResolvedValueOnce({
      data: { account_id: '1', items: [unverified], meta },
    });
    const state = await fixture();
    await state.select();
    expect(state.model.canLink.value).toBe(false);
    await state.model.submit('linked');
    expect(API.saveQueueAudioBinding).not.toHaveBeenCalled();
  });

  it('persists exactly the reviewed unit, queue, revision and immutable version through the native API', async () => {
    const state = await fixture();
    await state.select();
    await state.model.submit('linked');
    expect(API.saveQueueAudioBinding).toHaveBeenCalledOnce();
    expect(API.saveQueueAudioBinding).toHaveBeenCalledWith('1', '91', '7', {
      unit_id: '7',
      queue_id: '91',
      queue_revision: 'a'.repeat(64),
      idempotency_key: '00000000-0000-4000-8000-000000000001',
      reviewed: true,
      status: 'linked',
      audio_reference: { asset_id: '44', version_id: '51', sha256: sha },
    });
    expect(state.model.saved.value).toBe(true);
    expect(state.model.intent.value).toBeNull();
    expect(state.model.reviewed.value).toBe(false);
  });

  it('does not send a second write while the first reviewed request is pending', async () => {
    const state = await fixture();
    await state.select();
    let resolve;
    API.saveQueueAudioBinding.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const pending = state.model.submit('linked');
    await state.model.submit('linked');
    expect(API.saveQueueAudioBinding).toHaveBeenCalledOnce();
    resolve(received(API.saveQueueAudioBinding.mock.calls[0][3]));
    await pending;
    expect(state.model.saved.value).toBe(true);
  });

  it('recovers an uncertain response only through an explicit repeat of the same frozen intention', async () => {
    const state = await fixture();
    await state.select();
    API.saveQueueAudioBinding.mockRejectedValueOnce(
      new Error('SYNTHETIC lost acknowledgement')
    );
    await state.model.submit('linked');
    const original = API.saveQueueAudioBinding.mock.calls[0][3];
    expect(state.model.error.value).toBe('UNKNOWN_RESULT');
    expect(state.model.canRetry.value).toBe(true);
    expect(API.saveQueueAudioBinding).toHaveBeenCalledOnce();
    state.model.versionId.value = '999';
    await state.model.submit('unlinked');
    expect(API.saveQueueAudioBinding.mock.calls[1][3]).toBe(original);
    expect(state.model.saved.value).toBe(true);
  });

  it('requires reload and another review after a definitive revision conflict', async () => {
    const state = await fixture();
    await state.select();
    API.saveQueueAudioBinding.mockRejectedValueOnce({
      response: { status: 409 },
    });
    await state.model.submit('linked');
    expect(state.model.error.value).toBe('CONFLICT');
    expect(state.model.intent.value).toBeNull();
    expect(state.model.canLink.value).toBe(false);
    API.queueAudioBinding.mockResolvedValueOnce({
      data: {
        account_id: '1',
        item: { ...target(), queue_revision: 'c'.repeat(64) },
      },
    });
    await state.model.reloadTarget();
    state.model.versionId.value = '51';
    state.model.review(true);
    await state.model.submit('linked');
    expect(API.saveQueueAudioBinding.mock.calls[1][3].queue_revision).toBe(
      'c'.repeat(64)
    );
  });

  it('forgets late target metadata when the authorized actor context changes', async () => {
    const state = await fixture();
    let resolve;
    API.queueAudioBinding.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const pending = state.model.chooseQueue('91');
    state.contextKey.value = 'SYNTHETIC new actor context';
    await flushPromises();
    resolve({ data: { account_id: '1', item: target() } });
    await pending;
    expect(state.model.target.value).toBeNull();
    expect(state.model.queueId.value).toBe('');
    expect(state.onDenied).not.toHaveBeenCalled();
  });

  it('blocks submission immediately on permission withdrawal and then removes old metadata', async () => {
    const state = await fixture();
    await state.select();
    state.canManage.value = false;
    expect(state.model.canLink.value).toBe(false);
    await state.model.submit('linked');
    await flushPromises();
    expect(state.model.target.value).toBeNull();
    expect(state.model.versions.value).toEqual([]);
    expect(API.saveQueueAudioBinding).not.toHaveBeenCalled();
  });

  it('handles a current authorization denial without silently reloading or granting rights', async () => {
    const state = await fixture();
    API.queueAudioBinding.mockRejectedValueOnce({ response: { status: 403 } });
    await state.model.chooseQueue('91');
    expect(state.onDenied).toHaveBeenCalledOnce();
    expect(state.model.target.value).toBeNull();
    expect(state.model.canLink.value).toBe(false);
  });

  it('rejects a version response belonging to another unit instead of presenting its rows', async () => {
    API.audioVersions.mockResolvedValueOnce({
      data: {
        account_id: '1',
        items: [{ ...nativeVersion(), unit_id: '8' }],
        meta,
      },
    });
    const state = await fixture();
    expect(state.model.versions.value).toEqual([]);
    expect(state.model.error.value).toBe('LOAD_ERROR');
    expect(state.model.canLink.value).toBe(false);
  });

  it('does not claim success for a persistence receipt naming a different audio version', async () => {
    const state = await fixture();
    await state.select();
    API.saveQueueAudioBinding.mockImplementationOnce(
      async (_account, _id, _unit, body) => {
        const value = received(body);
        value.data.item.binding.audio_reference.version_id = '999';
        return value;
      }
    );
    await state.model.submit('linked');
    expect(state.model.saved.value).toBe(false);
    expect(state.model.error.value).toBe('UNKNOWN_RESULT');
    expect(state.model.intent.value).not.toBeNull();
  });

  it('requires explicit review before removing a link and never removes another asset by this editor', async () => {
    const binding = {
      status: 'linked',
      audio_reference: { asset_id: '44', version_id: '51', sha256: sha },
    };
    API.queueAudioBinding.mockResolvedValueOnce({
      data: { account_id: '1', item: target(binding) },
    });
    const state = await fixture();
    await state.select(false);
    expect(state.model.canUnlink.value).toBe(false);
    state.model.review(true);
    expect(state.model.canUnlink.value).toBe(true);
    await state.model.submit('unlinked');
    expect(API.saveQueueAudioBinding.mock.calls[0][3]).toMatchObject({
      status: 'unlinked',
      audio_reference: null,
    });
  });

  it('uses native queue and version pagination and invalidates previous selections when pages change', async () => {
    const state = await fixture();
    await state.select();
    state.model.queueSearch.value = 'SYNTHETIC next';
    await state.model.loadQueues(2);
    expect(API.queues).toHaveBeenLastCalledWith('1', {
      unit_id: '7',
      q: 'SYNTHETIC next',
      page: 2,
      per_page: 20,
    });
    expect(state.model.target.value).toBeNull();
    await state.model.loadVersions(2);
    expect(API.audioVersions).toHaveBeenLastCalledWith('1', '44', {
      page: 2,
      per_page: 20,
    });
    expect(state.model.versionId.value).toBe('');
    expect(state.model.canLink.value).toBe(false);
  });
});

it('keeps current links and requires a new review when the native catalogue rejects a retired new selection', async () => {
  const { model, select } = await fixture();
  await select();
  API.saveQueueAudioBinding.mockRejectedValueOnce({
    response: { status: 409, data: { error: 'institutional_audio_retired' } },
  });
  await model.submit('linked');
  expect(model.error.value).toBe('CONFLICT');
  expect(model.intent.value).toBeNull();
  expect(model.reviewed.value).toBe(false);
  expect(model.canRetry.value).toBe(false);
  expect(model.canLink.value).toBe(false);
  expect(API.saveQueueAudioBinding).toHaveBeenCalledOnce();
  await model.submit('linked');
  expect(API.saveQueueAudioBinding).toHaveBeenCalledOnce();
});
