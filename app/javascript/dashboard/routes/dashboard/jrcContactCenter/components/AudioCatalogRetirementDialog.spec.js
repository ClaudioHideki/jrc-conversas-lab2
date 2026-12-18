import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import { createI18n } from 'vue-i18n';
import locale from 'dashboard/i18n/locale/en/jrcContactCenter.json';
import API from 'dashboard/api/jrcContactCenter';
import AudioCatalogRetirementDialog from './AudioCatalogRetirementDialog.vue';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    audioAsset: vi.fn(),
    audioUsages: vi.fn(),
    audioQueueUsages: vi.fn(),
    retireAudioAsset: vi.fn(),
    retireAudioAssets: vi.fn(),
  },
}));
vi.mock('dashboard/components-next/dialog/Dialog.vue', async () => {
  const { h, ref } = await import('vue');
  return {
    default: {
      props: {
        disableConfirmButton: Boolean,
        confirmButtonLabel: String,
        cancelButtonLabel: String,
        dismissible: Boolean,
      },
      emits: ['confirm', 'close'],
      setup(props, { expose, emit, slots }) {
        const visible = ref(false);
        const close = () => {
          visible.value = false;
          emit('close');
        };
        expose({
          open: () => {
            visible.value = true;
          },
          close,
        });
        return () =>
          visible.value
            ? h('section', { role: 'dialog' }, [
                slots.default?.(),
                h(
                  'button',
                  {
                    'data-test-confirm': true,
                    disabled: props.disableConfirmButton,
                    onClick: () => emit('confirm'),
                  },
                  props.confirmButtonLabel
                ),
                h(
                  'button',
                  {
                    'data-test-close': true,
                    disabled: !props.dismissible,
                    onClick: close,
                  },
                  props.cancelButtonLabel
                ),
              ])
            : null;
      },
    },
  };
});
const item = () => ({
  id: '21',
  unit_id: '10',
  revision: 'a'.repeat(64),
  name: 'SYNTHETIC current audio',
  catalog_state: 'active',
  latest_version: { id: '22', sha256: 'b'.repeat(64) },
});
const dependencies = coverage => ({
  data: {
    account_id: '1',
    audio_asset_id: '21',
    unit_id: '10',
    coverage,
    provider_configuration_verified: false,
    items: [],
    meta: { page: 1, pages: 0, total: 0 },
  },
});
const source = () => ({ data: { account_id: '1', item: item() } });
const accepted = () => ({
  data: {
    account_id: '1',
    item: {
      ...item(),
      catalog_state: 'retired',
      catalog_retired_at: '2026-12-16T12:00:00Z',
    },
    replayed: false,
    files_preserved: true,
    references_preserved: true,
    provider_applied: false,
  },
});
const render = props =>
  mount(AudioCatalogRetirementDialog, {
    props: {
      accountId: '1',
      unitId: '10',
      contextKey: 'SYNTHETIC actor scope',
      asset: item(),
      canManage: true,
      ...props,
    },
    global: {
      plugins: [
        createI18n({ legacy: false, locale: 'en', messages: { en: locale } }),
      ],
    },
  });
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.resetAllMocks();
  API.audioAsset.mockResolvedValue(source());
  API.audioUsages.mockResolvedValue(
    dependencies('current_local_ivr_drafts_only')
  );
  API.audioQueueUsages.mockResolvedValue(
    dependencies('current_local_queue_bindings_only')
  );
  API.retireAudioAsset.mockResolvedValue(accepted());
});
const review = async wrapper => {
  await flushPromises();
  await wrapper.get('[data-review-audio-catalog-retirement]').setValue(true);
};

describe('reviewed catalogue-only audio retirement', () => {
  it('requires explicit review of the fresh native source and posts only its exact revision', async () => {
    const wrapper = render();
    await flushPromises();
    expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
    expect(wrapper.text()).toContain(
      'Arquivos, versões, histórico e vínculos atuais serão preservados'
    );
    expect(API.audioAsset).toHaveBeenCalledWith('1', '21');
    await review(wrapper);
    await wrapper.get('[data-test-confirm]').trigger('click');
    await flushPromises();
    expect(API.retireAudioAsset).toHaveBeenCalledWith('1', '21', {
      expected_revision: 'a'.repeat(64),
      reviewed: true,
    });
    expect(wrapper.emitted('saved')).toEqual([[accepted().data.item]]);
  });

  it('does not send a duplicate request while the first result remains unresolved', async () => {
    let settle;
    API.retireAudioAsset.mockImplementation(
      () =>
        new Promise(resolve => {
          settle = resolve;
        })
    );
    const wrapper = render();
    await review(wrapper);
    await wrapper.get('[data-test-confirm]').trigger('click');
    expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
    await wrapper.get('[data-test-confirm]').trigger('click');
    expect(API.retireAudioAsset).toHaveBeenCalledTimes(1);
    settle(accepted());
    await flushPromises();
    expect(wrapper.emitted('saved')).toHaveLength(1);
  });

  it.each(['account', 'unit'])(
    'does not expose a source from the wrong %s',
    async condition => {
      const data = source();
      data.data.item.name = 'SYNTHETIC hidden source';
      if (condition === 'account') data.data.account_id = '2';
      else data.data.item.unit_id = '20';
      API.audioAsset.mockResolvedValue(data);
      const wrapper = render();
      await flushPromises();
      expect(wrapper.text()).not.toContain('SYNTHETIC hidden source');
      expect(
        wrapper.find('[data-review-audio-catalog-retirement]').exists()
      ).toBe(false);
      expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
      expect(API.retireAudioAsset).not.toHaveBeenCalled();
    }
  );

  it('does not query or retire an audio when current configure authority is absent', async () => {
    const wrapper = render({ canManage: false });
    await flushPromises();
    expect(API.audioAsset).not.toHaveBeenCalled();
    expect(API.retireAudioAsset).not.toHaveBeenCalled();
    expect(wrapper.emitted('close')).toBeTruthy();
  });

  it('clears the old source when the profile or operational unit changes', async () => {
    const wrapper = render();
    await review(wrapper);
    await wrapper.setProps({
      contextKey: 'SYNTHETIC restricted profile',
      unitId: '20',
    });
    expect(wrapper.text()).not.toContain('SYNTHETIC current audio');
    expect(
      wrapper.find('[data-review-audio-catalog-retirement]').exists()
    ).toBe(false);
    expect(API.retireAudioAsset).not.toHaveBeenCalled();
    expect(wrapper.emitted('close')).toBeTruthy();
  });

  it('does not accept a late source result after authority is revoked', async () => {
    let settle;
    API.audioAsset.mockImplementation(
      () =>
        new Promise(resolve => {
          settle = resolve;
        })
    );
    const wrapper = render();
    await flushPromises();
    expect(API.audioAsset).toHaveBeenCalledTimes(1);
    expect(API.audioUsages).toHaveBeenCalledTimes(1);
    expect(API.audioQueueUsages).toHaveBeenCalledTimes(1);
    expect(typeof settle).toBe('function');
    await wrapper.setProps({ canManage: false });
    settle(source());
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC current audio');
    expect(API.retireAudioAsset).not.toHaveBeenCalled();
  });

  it('does not start queued source requests when authority is revoked before their first microtask', async () => {
    const wrapper = render();
    await wrapper.setProps({ canManage: false });
    await flushPromises();
    expect(API.audioAsset).not.toHaveBeenCalled();
    expect(API.audioUsages).not.toHaveBeenCalled();
    expect(API.audioQueueUsages).not.toHaveBeenCalled();
    expect(API.retireAudioAsset).not.toHaveBeenCalled();
    expect(wrapper.text()).not.toContain('SYNTHETIC current audio');
    expect(
      wrapper.find('[data-review-audio-catalog-retirement]').exists()
    ).toBe(false);
    expect(wrapper.emitted('close')).toBeTruthy();
  });

  it('withdraws the dialog on a native access denial without displaying provider error details', async () => {
    API.audioAsset.mockRejectedValue({
      response: { status: 403, data: { error: 'SYNTHETIC private error' } },
    });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.emitted('denied')).toBeTruthy();
    expect(wrapper.emitted('close')).toBeTruthy();
    expect(wrapper.text()).not.toContain('SYNTHETIC private error');
    expect(API.retireAudioAsset).not.toHaveBeenCalled();
  });

  it('requires a new review after a revision conflict without an implicit retry', async () => {
    API.retireAudioAsset.mockRejectedValue({ response: { status: 409 } });
    const wrapper = render();
    await review(wrapper);
    await wrapper.get('[data-test-confirm]').trigger('click');
    await flushPromises();
    expect(wrapper.text()).toContain('O áudio mudou após a consulta');
    expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
    expect(wrapper.find('[data-retry-audio-catalog-retirement]').exists()).toBe(
      false
    );
    expect(API.retireAudioAsset).toHaveBeenCalledTimes(1);
    expect(wrapper.emitted('saved')).toBeUndefined();
  });

  it('retains an uncertain request and retries only the same explicitly reviewed body', async () => {
    API.retireAudioAsset
      .mockRejectedValueOnce(new Error('SYNTHETIC network failure'))
      .mockResolvedValue(accepted());
    const wrapper = render();
    await review(wrapper);
    await wrapper.get('[data-test-confirm]').trigger('click');
    await flushPromises();
    const original = API.retireAudioAsset.mock.calls[0][2];
    expect(wrapper.emitted('saved')).toBeUndefined();
    await wrapper.get('[data-retry-audio-catalog-retirement]').trigger('click');
    await flushPromises();
    expect(API.retireAudioAsset).toHaveBeenCalledTimes(2);
    expect(API.retireAudioAsset.mock.calls[1]).toEqual(['1', '21', original]);
    expect(API.retireAudioAsset.mock.calls[1][2]).toBe(original);
    expect(wrapper.emitted('saved')).toHaveLength(1);
  });

  it('does not silently accept an incomplete preservation receipt', async () => {
    const result = accepted();
    result.data.references_preserved = false;
    API.retireAudioAsset.mockResolvedValue(result);
    const wrapper = render();
    await review(wrapper);
    await wrapper.get('[data-test-confirm]').trigger('click');
    await flushPromises();
    expect(wrapper.emitted('saved')).toBeUndefined();
    expect(wrapper.find('[data-retry-audio-catalog-retirement]').exists()).toBe(
      true
    );
    expect(API.retireAudioAsset).toHaveBeenCalledTimes(1);
  });

  it('does not retire again when the fresh source already reports a retired catalogue identity', async () => {
    API.audioAsset.mockResolvedValue(accepted());
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).toContain('Este áudio já foi retirado do catálogo');
    expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
    expect(
      wrapper.find('[data-review-audio-catalog-retirement]').exists()
    ).toBe(false);
    expect(API.retireAudioAsset).not.toHaveBeenCalled();
  });

  it('does not publish a late success into another account or profile context', async () => {
    let settle;
    API.retireAudioAsset.mockImplementation(
      () =>
        new Promise(resolve => {
          settle = resolve;
        })
    );
    const wrapper = render();
    await review(wrapper);
    await wrapper.get('[data-test-confirm]').trigger('click');
    await wrapper.setProps({
      accountId: '2',
      contextKey: 'SYNTHETIC other account',
    });
    settle(accepted());
    await flushPromises();
    expect(wrapper.emitted('saved')).toBeUndefined();
    expect(wrapper.text()).not.toContain('SYNTHETIC current audio');
  });
});

it('requires actual current local dependency checks and displays the preserved references without claiming provider coverage', async () => {
  const ivr = dependencies('current_local_ivr_drafts_only');
  ivr.data.items = [{ draft_id: '31', name: 'SYNTHETIC current URA' }];
  ivr.data.meta.total = 1;
  const queues = dependencies('current_local_queue_bindings_only');
  queues.data.items = [
    { queue_id: '41', queue_name: 'SYNTHETIC current queue' },
  ];
  queues.data.meta.total = 1;
  API.audioUsages.mockResolvedValueOnce(ivr);
  API.audioQueueUsages.mockResolvedValueOnce(queues);
  const wrapper = render();
  await flushPromises();
  expect(wrapper.get('[data-audio-retirement-usages]').text()).toContain(
    'SYNTHETIC current URA'
  );
  expect(wrapper.get('[data-audio-retirement-usages]').text()).toContain(
    'SYNTHETIC current queue'
  );
  expect(wrapper.text()).toContain('Não confirma vínculos publicados no PABX');
  expect(API.audioUsages).toHaveBeenCalledWith('1', '21', {
    page: 1,
    per_page: 5,
  });
  expect(API.audioQueueUsages).toHaveBeenCalledWith('1', '21', {
    page: 1,
    per_page: 5,
  });
  expect(API.retireAudioAsset).not.toHaveBeenCalled();
});
it('does not treat an unavailable or foreign dependency source as an empty list permitting retirement', async () => {
  const sourceData = dependencies('current_local_queue_bindings_only');
  sourceData.data.unit_id = '20';
  sourceData.data.items = [
    { queue_id: '41', queue_name: 'SYNTHETIC hidden queue' },
  ];
  sourceData.data.meta.total = 1;
  API.audioQueueUsages.mockResolvedValueOnce(sourceData);
  const wrapper = render();
  await flushPromises();
  expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
  expect(wrapper.find('[data-review-audio-catalog-retirement]').exists()).toBe(
    false
  );
  expect(wrapper.text()).not.toContain('SYNTHETIC hidden queue');
  expect(API.retireAudioAsset).not.toHaveBeenCalled();
});

const prepareSelectedSources = () => {
  API.audioAsset.mockImplementation((account, id) =>
    Promise.resolve({
      data: {
        account_id: account,
        item: { ...item(), id, name: 'SYNTHETIC selected ' + id },
      },
    })
  );
  API.audioUsages.mockImplementation((account, id) =>
    Promise.resolve({
      data: {
        ...dependencies('current_local_ivr_drafts_only').data,
        account_id: account,
        audio_asset_id: id,
      },
    })
  );
  API.audioQueueUsages.mockImplementation((account, id) =>
    Promise.resolve({
      data: {
        ...dependencies('current_local_queue_bindings_only').data,
        account_id: account,
        audio_asset_id: id,
      },
    })
  );
};
const acceptedSelection = () => ({
  data: {
    account_id: '1',
    unit_id: '10',
    files_preserved: true,
    references_preserved: true,
    provider_applied: false,
    replayed: false,
    items: ['21', '31'].map(id => ({
      ...accepted().data.item,
      id,
      name: 'SYNTHETIC selected ' + id,
    })),
  },
});
const selectedProps = () => ({
  asset: null,
  selection: [{ assetId: '21' }, { assetId: '31' }],
});

it('reviews exactly the selected fresh sources and submits one immutable atomic body without duplicate writes', async () => {
  prepareSelectedSources();
  let settle;
  API.retireAudioAssets.mockImplementation(
    () =>
      new Promise(resolve => {
        settle = resolve;
      })
  );
  const wrapper = render(selectedProps());
  await review(wrapper);
  expect(
    wrapper
      .findAll('[data-audio-catalog-retirement-name]')
      .map(node => node.text())
  ).toEqual(['SYNTHETIC selected 21', 'SYNTHETIC selected 31']);
  await wrapper.get('[data-test-confirm]').trigger('click');
  await wrapper.get('[data-test-confirm]').trigger('click');
  expect(API.retireAudioAssets).toHaveBeenCalledTimes(1);
  expect(API.retireAudioAssets).toHaveBeenCalledWith('1', {
    unit_id: '10',
    reviewed: true,
    items: [
      { audio_asset_id: '21', expected_revision: 'a'.repeat(64) },
      { audio_asset_id: '31', expected_revision: 'a'.repeat(64) },
    ],
  });
  expect(API.retireAudioAsset).not.toHaveBeenCalled();
  settle(acceptedSelection());
  await flushPromises();
  expect(wrapper.emitted('saved')).toEqual([[acceptedSelection().data.items]]);
});

it('does not accept a partial selected receipt and retries only the exact already reviewed selection', async () => {
  prepareSelectedSources();
  const partial = acceptedSelection();
  partial.data.items.pop();
  API.retireAudioAssets
    .mockResolvedValueOnce(partial)
    .mockResolvedValueOnce(acceptedSelection());
  const wrapper = render(selectedProps());
  await review(wrapper);
  await wrapper.get('[data-test-confirm]').trigger('click');
  await flushPromises();
  expect(wrapper.emitted('saved')).toBeUndefined();
  const body = API.retireAudioAssets.mock.calls[0][1];
  await wrapper.get('[data-retry-audio-catalog-retirement]').trigger('click');
  await flushPromises();
  expect(API.retireAudioAssets.mock.calls[1][1]).toBe(body);
  expect(wrapper.emitted('saved')).toEqual([[acceptedSelection().data.items]]);
});

it('withdraws the complete selection if any selected native source belongs to another unit', async () => {
  prepareSelectedSources();
  API.audioAsset.mockImplementation((account, id) =>
    Promise.resolve({
      data: {
        account_id: account,
        item: {
          ...item(),
          id,
          unit_id: id === '31' ? '20' : '10',
          name: 'SYNTHETIC must not leak ' + id,
        },
      },
    })
  );
  const wrapper = render(selectedProps());
  await flushPromises();
  expect(wrapper.text()).not.toContain('SYNTHETIC must not leak');
  expect(wrapper.find('[data-review-audio-catalog-retirement]').exists()).toBe(
    false
  );
  expect(wrapper.get('[data-test-confirm]').element.disabled).toBe(true);
  expect(API.retireAudioAssets).not.toHaveBeenCalled();
});
