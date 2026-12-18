import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { computed, defineComponent, h, reactive, ref } from 'vue';
import { enableAutoUnmount, flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import AudioAssetLibrary from './AudioAssetLibrary.vue';
import AudioLibraryPreview from './AudioLibraryPreview.vue';
import AudioInspectionHistory from './AudioInspectionHistory.vue';
import AudioCaptureDraft from './AudioCaptureDraft.vue';
import AudioCatalogRetirementDialog from './AudioCatalogRetirementDialog.vue';

const mocks = vi.hoisted(() => ({ route: null, replace: vi.fn(), user: null }));
vi.mock('vue-router', () => ({
  useRoute: () => mocks.route,
  useRouter: () => ({ replace: mocks.replace }),
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => mocks.user,
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    audioAssets: vi.fn(),
    audioAsset: vi.fn(),
    audioVersions: vi.fn(),
    duplicateAudioAsset: vi.fn(),
    audioArchive: vi.fn(),
    audioUsages: vi.fn(),
    audioQueueUsages: vi.fn(),
    updateAudioAsset: vi.fn(),
    receiveAudioAsset: vi.fn(),
    receiveAudioVersion: vi.fn(),
    configurationRecord: vi.fn(),
  },
}));
const Dialog = defineComponent({
  props: { disableConfirmButton: Boolean },
  emits: ['confirm', 'close'],
  setup(props, { expose, emit }) {
    const visible = ref(false);
    expose({
      open: () => {
        visible.value = true;
      },
      close: () => {
        visible.value = false;
        emit('close');
      },
    });
    return {
      visible,
      disabled: computed(() => props.disableConfirmButton),
      confirm: () => emit('confirm'),
    };
  },
  template:
    '<form v-if="visible" role="dialog" @submit.prevent="confirm"><slot /><button type="submit" data-submit :disabled="disabled"></button></form>',
});
const row = {
  id: '44',
  unit_id: '10',
  name: 'SYNTHETIC private message',
  description: 'SYNTHETIC description',
  folder_id: null,
  revision: 'a'.repeat(64),
  latest_version: {
    id: '90',
    audio_asset_id: '44',
    unit_id: '10',
    number: 2,
    file_name: 'SYNTHETIC.wav',
    content_type: 'audio/wav',
    sha256: 'f'.repeat(64),
    byte_size: 60,
    ready: false,
    security_state: 'not_verified',
  },
};
const context = {
  capabilities: { configure: true },
  units: [{ id: '10' }, { id: '11' }],
};
const fixture = (stubs = {}) =>
  mount(AudioAssetLibrary, {
    props: { accountId: '1', unitId: '10', folderId: '', context },
    global: {
      stubs: {
        Dialog,
        AudioFolderPicker: true,
        AudioCatalogRetirementDialog: true,
        ...stubs,
      },
    },
  });
const archiveFixture = async () => {
  const item = structuredClone(row);
  item.latest_version.technical_verification = { id: '100', ready: true };
  API.audioAssets.mockResolvedValueOnce({
    data: {
      items: [item],
      meta: { total: 1, pages: 1 },
      max_upload_bytes: 1000,
      archive_limits: { max_entries: 20, max_bytes: 1000 },
    },
  });
  API.audioAsset.mockResolvedValueOnce({ data: { account_id: '1', item } });
  API.audioUsages.mockResolvedValueOnce({
    data: {
      account_id: '1',
      unit_id: '10',
      audio_asset_id: '44',
      coverage: 'current_local_ivr_drafts_only',
      provider_configuration_verified: false,
      meta: { total: 0 },
    },
  });
  const wrapper = fixture();
  await flushPromises();
  return wrapper;
};
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.clearAllMocks();
  mocks.route = reactive({ query: {} });
  mocks.user = ref({
    id: 7,
    accounts: [
      {
        id: 1,
        role: 'administrator',
        permissions: ['jrc_contact_center_configure'],
      },
    ],
  });
  API.audioAssets.mockResolvedValue({
    data: {
      items: [structuredClone(row)],
      meta: { page: 1, pages: 2, total: 21 },
      max_upload_bytes: 1000,
      archive_limits: { max_entries: 20, max_bytes: 1000 },
    },
  });
  API.audioAsset.mockResolvedValue({
    data: { account_id: '1', item: structuredClone(row) },
  });
  API.audioQueueUsages.mockResolvedValue({
    data: {
      account_id: '1',
      unit_id: '10',
      audio_asset_id: '44',
      coverage: 'current_local_queue_bindings_only',
      provider_configuration_verified: false,
      meta: { total: 0 },
    },
  });
  API.updateAudioAsset.mockResolvedValue({
    data: { account_id: '1', item: row },
  });
  API.audioVersions.mockResolvedValue({
    data: {
      items: [
        {
          ...row.latest_version,
          id: '90',
          created_by_name: 'SYNTHETIC creator',
          sha256: 'f'.repeat(64),
        },
      ],
      meta: { page: 1, pages: 1, total: 1 },
    },
  });
});

describe('unit scoped private audio metadata UI', () => {
  it('restores the applied name order and includes it in the authorized native request', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_sort: 'name_desc',
      audio_file_q: 'SYNTHETIC',
      audio_file_page: 2,
    };
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[data-audio-file-sort]').element.value).toBe(
      'name_desc'
    );
    expect(API.audioAssets).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({
        unit_id: '10',
        q: 'SYNTHETIC',
        sort: 'name_desc',
        page: 2,
      })
    );
  });

  it('applies a name order with the other filters and resets only list pagination', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_page: 2,
      audio_file_source: 'user_upload',
      unrelated: 'preserved',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-file-sort]').setValue('name_desc');
    await wrapper.get('form').trigger('submit');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_q: undefined,
        audio_file_page: 1,
        audio_file_source: 'user_upload',
        audio_file_sort: 'name_desc',
      },
    });
  });

  it('clears the applied order back to the original ascending default without losing unit context', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_sort: 'name_desc',
      audio_file_q: 'SYNTHETIC',
      audio_file_page: 2,
      unrelated: 'preserved',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('form').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_q: undefined,
        audio_file_page: 1,
        audio_file_sort: undefined,
      },
    });
    expect(wrapper.get('[data-audio-file-sort]').element.value).toBe(
      'name_asc'
    );
  });

  it('does not let a delayed ascending response overwrite the newly applied descending list', async () => {
    let finish;
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = fixture();
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 1, pages: 0, total: 0 },
        max_upload_bytes: 1000,
      },
    });
    mocks.route.query.audio_file_sort = 'name_desc';
    await flushPromises();
    finish({
      data: {
        items: [structuredClone(row)],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ unit_id: '10', sort: 'name_desc' })
    );
  });

  it('withdraws an ordered in-flight list when current configuration access disappears', async () => {
    mocks.route.query.audio_file_sort = 'name_desc';
    let finish;
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = fixture();
    await wrapper.setProps({
      context: { capabilities: { configure: false }, units: [] },
    });
    finish({
      data: {
        items: [structuredClone(row)],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(wrapper.find('[data-audio-file-sort]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenCalledTimes(1);
  });

  it('retries a temporary list failure once with the applied filters and page intact', async () => {
    mocks.route.query = {
      audio_file_q: 'SYNTHETIC applied',
      audio_file_source: 'user_upload',
      audio_file_purpose: 'SYNTHETIC purpose',
      audio_file_format: 'audio/wav',
      audio_file_inspection: 'clean',
      audio_file_page: 2,
      audio_file_size: 50,
    };
    API.audioAssets.mockRejectedValueOnce({ response: { status: 503 } });
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    await wrapper
      .get('[data-audio-file-search]')
      .setValue('SYNTHETIC unapplied');
    const retry = wrapper.get('[data-retry-audio-assets]');
    expect(retry.text()).toBe('JRC_CONTACT_CENTER.AUDIO_FOLDERS.RETRY');
    await Promise.all([retry.trigger('click'), retry.trigger('click')]);
    await flushPromises();
    expect(API.audioAssets).toHaveBeenCalledTimes(2);
    expect(API.audioAssets.mock.calls[1]).toEqual([
      '1',
      {
        unit_id: '10',
        folder_id: '',
        q: 'SYNTHETIC applied',
        source_kind: 'user_upload',
        purpose: 'SYNTHETIC purpose',
        content_type: 'audio/wav',
        inspection_state: 'clean',
        page: 2,
        per_page: 50,
      },
    ]);
    expect(mocks.replace).not.toHaveBeenCalled();
    expect(wrapper.get('[data-audio-file-search]').element.value).toBe(
      'SYNTHETIC unapplied'
    );
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(true);
    expect(wrapper.find('[data-retry-audio-assets]').exists()).toBe(false);
  });

  it('ignores a delayed retry response after the account and unit change', async () => {
    let finish;
    API.audioAssets.mockRejectedValueOnce({ response: { status: 503 } });
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [{ ...row, id: '55', unit_id: '20', name: 'SYNTHETIC current' }],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-retry-audio-assets]').trigger('click');
    await wrapper.setProps({
      accountId: '2',
      unitId: '20',
      context: { capabilities: { configure: true }, units: [{ id: '20' }] },
    });
    await flushPromises();
    finish({
      data: {
        items: [row],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.text()).toContain('SYNTHETIC current');
    expect(wrapper.text()).not.toContain(row.name);
    expect(API.audioAssets).toHaveBeenLastCalledWith(
      '2',
      expect.objectContaining({ unit_id: '20' })
    );
    expect(wrapper.find('[data-retry-audio-assets]').exists()).toBe(false);
  });

  it('removes list recovery when the retry reveals revoked access', async () => {
    API.audioAssets.mockRejectedValueOnce({ response: { status: 503 } });
    API.audioAssets.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-retry-audio-assets]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-retry-audio-assets]').exists()).toBe(false);
    expect(wrapper.find('[data-audio-asset]').exists()).toBe(false);
    expect(wrapper.get('[role="alert"]').text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.ERROR'
    );
    expect(wrapper.emitted('denied')).toHaveLength(1);
    expect(API.audioAssets).toHaveBeenCalledTimes(2);
  });

  it('keeps direct row playback unavailable for unverified versions without reading private details', async () => {
    const wrapper = fixture({ AudioLibraryPreview: true });
    await flushPromises();
    expect(
      wrapper.get('[data-preview-audio-asset="44"]').element.disabled
    ).toBe(true);
    await wrapper.get('[data-preview-audio-asset="44"]').trigger('click');
    expect(wrapper.findComponent(AudioLibraryPreview).exists()).toBe(false);
    expect(API.audioAsset).not.toHaveBeenCalled();
  });

  it('opens the selected verified row in the native preview and preserves list state when closing it', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = { id: '12', ready: true };
    API.audioAssets.mockResolvedValue({
      data: {
        items: [item],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture({ AudioLibraryPreview: true });
    await flushPromises();
    await wrapper.get('[data-preview-audio-asset="44"]').trigger('click');
    const preview = wrapper.getComponent(AudioLibraryPreview);
    expect(preview.props()).toMatchObject({
      accountId: '1',
      unitId: '10',
      asset: item,
      canManage: true,
    });
    preview.vm.$emit('close');
    await flushPromises();
    expect(wrapper.findComponent(AudioLibraryPreview).exists()).toBe(false);
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(true);
    expect(API.audioAssets).toHaveBeenCalledOnce();
  });

  it('unmounts direct private playback on an account profile or unit context change', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = { id: '12', ready: true };
    API.audioAssets.mockResolvedValue({
      data: {
        items: [item],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture({ AudioLibraryPreview: true });
    await flushPromises();
    await wrapper.get('[data-preview-audio-asset="44"]').trigger('click');
    expect(wrapper.findComponent(AudioLibraryPreview).exists()).toBe(true);
    await wrapper.setProps({ unitId: '11' });
    await flushPromises();
    expect(wrapper.findComponent(AudioLibraryPreview).exists()).toBe(false);
  });

  it('passes only the byte-admitted native selection to copying and clears partial outcomes on scope changes', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = { id: '100', ready: true };
    API.audioAssets.mockResolvedValue({
      data: {
        items: [item],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
        archive_limits: { max_entries: 20, max_bytes: 1000 },
        move_limits: { max_entries: 20 },
      },
    });
    const wrapper = fixture({
      AudioSelectedCopiesDialog: {
        props: { selection: Array, admitted: Boolean },
        emits: ['settled'],
        setup(props, { emit }) {
          return () =>
            h(
              'button',
              {
                'data-native-copy-outcome': true,
                'data-admitted': String(props.admitted),
                'data-selected': props.selection.length,
                onClick: () =>
                  emit('settled', {
                    confirmed: [{ item: { id: '80' } }],
                    uncertain: 1,
                    blocked: 0,
                    pending: 1,
                  }),
              },
              'SYNTHETIC verified child outcome'
            );
        },
      },
    });
    await flushPromises();
    expect(
      wrapper.get('[data-native-copy-outcome]').attributes('data-admitted')
    ).toBe('false');
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    expect(
      wrapper.get('[data-native-copy-outcome]').attributes('data-admitted')
    ).toBe('true');
    expect(
      wrapper.get('[data-native-copy-outcome]').attributes('data-selected')
    ).toBe('1');
    await wrapper.get('[data-native-copy-outcome]').trigger('click');
    await flushPromises();
    expect(API.audioAssets).toHaveBeenCalledTimes(2);
    expect(
      wrapper.get('[data-audio-selected-copies-settled]').attributes()
    ).toEqual(
      expect.objectContaining({ 'data-confirmed': '1', 'data-uncertain': '1' })
    );
    expect(
      wrapper.get('[data-native-copy-outcome]').attributes('data-selected')
    ).toBe('0');
    mocks.user.value.accounts[0].permissions = [
      'jrc_contact_center_recordings_listen',
    ];
    await wrapper.setProps({
      context: { capabilities: { configure: false }, units: [] },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-selected-copies-settled]').exists()).toBe(
      false
    );
    expect(API.duplicateAudioAsset).not.toHaveBeenCalled();
  });

  it('does not convert metadata-only organization into permission to duplicate private file bytes', async () => {
    API.audioAssets.mockResolvedValue({
      data: {
        items: [{ ...structuredClone(row), latest_version: null }],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
        archive_limits: { max_entries: 20, max_bytes: 1000 },
        move_limits: { max_entries: 20 },
      },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-selection-purpose]').setValue('organize');
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    expect(
      wrapper.get('[data-open-audio-selected-move]').element.disabled
    ).toBe(false);
    expect(
      wrapper.get('[data-open-audio-selected-copies]').element.disabled
    ).toBe(true);
    expect(wrapper.get('[data-open-audio-archive]').element.disabled).toBe(
      true
    );
    expect(API.duplicateAudioAsset).not.toHaveBeenCalled();
  });

  it('names the native inspection filter without presenting a scanner result as byte-readiness or publication', async () => {
    const wrapper = fixture();
    await flushPromises();
    const control = wrapper.get('[data-audio-file-inspection-filter]');
    expect(wrapper.get(`label[for="${control.attributes('id')}"]`).text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.INSPECTION_FILTER'
    );
    expect(
      control.findAll('option').map(option => option.element.value)
    ).toEqual([
      '',
      'no_file',
      'uninspected',
      'clean',
      'infected',
      'unavailable',
      'checksum_mismatch',
    ]);
    expect(wrapper.get('[data-audio-inspection-filter-note]').text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.INSPECTION_FILTER_NOTE'
    );
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.disabled
    ).toBe(true);
  });

  it('loads the inspection criterion from the native route before scoped totals and preserves it on pagination', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_inspection: 'unavailable',
      audio_file_q: 'SYNTHETIC',
      unrelated: 'preserved',
    };
    const wrapper = fixture();
    await flushPromises();
    expect(
      wrapper.get('[data-audio-file-inspection-filter]').element.value
    ).toBe('unavailable');
    expect(API.audioAssets).toHaveBeenCalledWith('1', {
      unit_id: '10',
      folder_id: '',
      page: 1,
      per_page: 20,
      q: 'SYNTHETIC',
      inspection_state: 'unavailable',
    });
    await wrapper.get('nav').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: { ...mocks.route.query, audio_file_page: 2 },
    });
  });

  it('applies reviewed inspection and other filter drafts without losing the native unit or unrelated route state', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_page: 2,
      unrelated: 'preserved',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper
      .get('[data-audio-file-inspection-filter]')
      .setValue('uninspected');
    await wrapper
      .get('[data-audio-file-source-filter]')
      .setValue('user_upload');
    await wrapper.get('form').trigger('submit');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_page: 1,
        audio_file_q: undefined,
        audio_file_source: 'user_upload',
        audio_file_inspection: 'uninspected',
      },
    });
  });

  it('removes an active inspection filter together with every other criterion and resets pagination', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_page: 2,
      audio_file_q: 'SYNTHETIC',
      audio_file_source: 'user_upload',
      audio_file_format: 'audio/wav',
      audio_file_inspection: 'unavailable',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('form').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_page: 1,
        audio_file_q: undefined,
        audio_file_source: undefined,
        audio_file_format: undefined,
        audio_file_inspection: undefined,
      },
    });
    expect(
      wrapper.get('[data-audio-file-inspection-filter]').element.value
    ).toBe('');
  });

  it('ignores a delayed unfiltered response after the operator requests a native inspection criterion', async () => {
    let finish;
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = fixture();
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 1, pages: 0, total: 0 },
        max_upload_bytes: 1000,
      },
    });
    mocks.route.query.audio_file_inspection = 'infected';
    await flushPromises();
    finish({
      data: {
        items: [structuredClone(row)],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ inspection_state: 'infected' })
    );
  });

  it('keeps an invalid native inspection filter failed rather than silently loading a broader list', async () => {
    mocks.route.query.audio_file_inspection = 'ready';
    API.audioAssets.mockRejectedValueOnce({
      response: {
        status: 422,
        data: { error: 'invalid_institutional_audio_filter' },
      },
    });
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain(
      'JRC_CONTACT_CENTER.AUDIO_FILES.ERROR'
    );
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenCalledOnce();
  });

  it('does not offer organizing metadata until the native server advertises its bounded capability', async () => {
    const wrapper = fixture();
    await flushPromises();
    expect(
      wrapper.get('[data-audio-selection-purpose] option[value="organize"]')
        .element.disabled
    ).toBe(true);
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.disabled
    ).toBe(true);
    expect(
      wrapper.get('[data-open-audio-selected-move]').element.disabled
    ).toBe(true);
    expect(API.audioArchive).not.toHaveBeenCalled();
  });

  it('organizes an explicit no-file native record without exposing a download action or inventing byte totals', async () => {
    API.audioAssets.mockResolvedValue({
      data: {
        items: [{ ...structuredClone(row), latest_version: null }],
        meta: { total: 1, pages: 1 },
        archive_limits: { max_entries: 20, max_bytes: 1000 },
        move_limits: { max_entries: 20 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-selection-purpose]').setValue('organize');
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    expect(
      wrapper
        .get('[data-audio-organization-selection]')
        .attributes('data-count')
    ).toBe('1');
    expect(wrapper.get('[data-open-audio-archive]').element.disabled).toBe(
      true
    );
    expect(
      wrapper.get('[data-open-audio-selected-move]').element.disabled
    ).toBe(false);
    expect(wrapper.get('[data-audio-archive-controls]').text()).not.toContain(
      'AUDIO_ARCHIVE.SELECTION'
    );
    expect(API.audioArchive).not.toHaveBeenCalled();
    expect(API.audioVersions).not.toHaveBeenCalled();
  });

  it('keeps organization of an uninspected large file separate and clears it on switching back to download', async () => {
    const item = structuredClone(row);
    item.latest_version.byte_size = 1001;
    API.audioAssets.mockResolvedValue({
      data: {
        items: [item],
        meta: { total: 1, pages: 1 },
        archive_limits: { max_entries: 20, max_bytes: 1000 },
        move_limits: { max_entries: 20 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-selection-purpose]').setValue('organize');
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.disabled
    ).toBe(false);
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    expect(
      wrapper.get('[data-open-audio-selected-move]').element.disabled
    ).toBe(false);
    await wrapper.get('[data-audio-selection-purpose]').setValue('download');
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.checked
    ).toBe(false);
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.disabled
    ).toBe(true);
    expect(
      wrapper.get('[data-open-audio-selected-move]').element.disabled
    ).toBe(true);
    expect(API.audioArchive).not.toHaveBeenCalled();
  });

  it('forgets organized metadata when the authenticated profile loses configuration authority', async () => {
    API.audioAssets.mockResolvedValue({
      data: {
        items: [structuredClone(row)],
        meta: { total: 1, pages: 1 },
        archive_limits: { max_entries: 20, max_bytes: 1000 },
        move_limits: { max_entries: 20 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-selection-purpose]').setValue('organize');
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    await wrapper.setProps({
      context: { ...context, capabilities: { configure: false } },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-archive-controls]').exists()).toBe(false);
    expect(wrapper.find('[data-open-audio-selected-move]').exists()).toBe(
      false
    );
    expect(API.audioArchive).not.toHaveBeenCalled();
  });

  it('passes the current reviewed selection to the native move dialog and clears it after a validated success receipt', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = { id: '100', ready: true };
    API.audioAssets.mockResolvedValue({
      data: {
        items: [item],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
        archive_limits: { max_entries: 20, max_bytes: 1000 },
      },
    });
    const wrapper = fixture({
      AudioSelectedMoveDialog: {
        props: { selection: Array },
        emits: ['saved'],
        setup(props, { emit }) {
          return () =>
            h(
              'button',
              {
                'data-unit-move-receipt': true,
                'data-selected': props.selection.length,
                onClick: () => emit('saved', [{ id: '44' }]),
              },
              'SYNTHETIC validated child receipt'
            );
        },
      },
    });
    await flushPromises();
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    expect(
      wrapper.get('[data-unit-move-receipt]').attributes('data-selected')
    ).toBe('1');
    await wrapper.get('[data-unit-move-receipt]').trigger('click');
    await flushPromises();
    expect(API.audioAssets).toHaveBeenCalledTimes(2);
    expect(
      wrapper.get('[data-unit-move-receipt]').attributes('data-selected')
    ).toBe('0');
    expect(
      wrapper.get('[data-audio-selected-move-saved]').attributes('data-count')
    ).toBe('1');
  });

  it('removes a prior move receipt when the native operator profile or unit context changes', async () => {
    const wrapper = fixture({
      AudioSelectedMoveDialog: {
        emits: ['saved'],
        setup(_props, { emit }) {
          return () =>
            h(
              'button',
              {
                'data-unit-move-receipt': true,
                onClick: () => emit('saved', [{ id: '44' }]),
              },
              'SYNTHETIC validated child receipt'
            );
        },
      },
    });
    await flushPromises();
    await wrapper.get('[data-unit-move-receipt]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-audio-selected-move-saved]').exists()).toBe(
      true
    );
    mocks.user.value.accounts[0].permissions = [
      'jrc_contact_center_recordings_listen',
    ];
    await wrapper.setProps({
      context: { capabilities: { configure: false }, units: [] },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-selected-move-saved]').exists()).toBe(
      false
    );
  });

  it('keeps selected download disabled for quarantined rows and never requests bytes implicitly', async () => {
    const wrapper = fixture();
    await flushPromises();
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.disabled
    ).toBe(true);
    expect(wrapper.get('[data-open-audio-archive]').element.disabled).toBe(
      true
    );
    expect(API.audioArchive).not.toHaveBeenCalled();
  });

  it('reviews a pinned selected source in the native dialog without authorizing an automatic download', async () => {
    const wrapper = await archiveFixture();
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    expect(wrapper.get('[data-open-audio-archive]').element.disabled).toBe(
      false
    );
    await wrapper.get('[data-open-audio-archive]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-audio-archive-dialog]').text()).toContain(
      row.name
    );
    expect(wrapper.get('[data-review-audio-archive]').element.disabled).toBe(
      false
    );
    expect(API.audioQueueUsages).toHaveBeenCalledTimes(1);
    expect(API.audioQueueUsages).toHaveBeenCalledWith('1', '44', {
      page: 1,
      per_page: 1,
    });
    expect(wrapper.get('[data-audio-archive-dialog]').text()).toContain(
      row.latest_version.sha256
    );
    expect(
      wrapper
        .get('[data-audio-archive-dialog]')
        .element.closest('form')
        .querySelector('[data-submit]').disabled
    ).toBe(true);
    expect(API.audioArchive).not.toHaveBeenCalled();
    await wrapper.setProps({
      context: { capabilities: { configure: false }, units: [] },
    });
    expect(wrapper.find('[data-audio-archive-dialog]').exists()).toBe(false);
  });

  it('withdraws the pinned selection when the current native queue-usage authority is denied', async () => {
    const wrapper = await archiveFixture();
    API.audioQueueUsages.mockRejectedValueOnce({
      response: { status: 403 },
    });
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    await wrapper.get('[data-open-audio-archive]').trigger('click');
    await flushPromises();
    expect(API.audioQueueUsages).toHaveBeenCalledTimes(1);
    expect(wrapper.find('[data-audio-archive-dialog]').exists()).toBe(false);
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain(row.name);
    expect(wrapper.emitted('denied')).toHaveLength(1);
    expect(API.audioArchive).not.toHaveBeenCalled();
  });

  it('clears selected private metadata when native list navigation changes page or filter', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = { id: '100', ready: true };
    API.audioAssets.mockResolvedValue({
      data: {
        items: [item],
        meta: { total: 21, pages: 2 },
        max_upload_bytes: 1000,
        archive_limits: { max_entries: 20, max_bytes: 1000 },
      },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
    mocks.route.query.audio_file_page = 2;
    await flushPromises();
    expect(
      wrapper.get('[data-audio-archive-select="44"]').element.checked
    ).toBe(false);
    expect(wrapper.get('[data-open-audio-archive]').element.disabled).toBe(
      true
    );
    expect(API.audioArchive).not.toHaveBeenCalled();
  });

  it('keeps duplication disabled for a quarantined file instead of presenting it as technically ready', async () => {
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[data-copy-audio-asset="44"]').element.disabled).toBe(
      true
    );
    expect(API.duplicateAudioAsset).not.toHaveBeenCalled();
    expect(wrapper.find('[data-audio-copy-source]').exists()).toBe(false);
  });

  it('opens the existing reviewed editor in copy mode with pinned metadata and no upload or microphone controls', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = { ready: true };
    item.latest_version.source_kind = 'user_upload';
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [item],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
      },
    });
    API.audioAsset.mockResolvedValueOnce({ data: { account_id: '1', item } });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-copy-audio-asset="44"]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-audio-copy-source]').text()).toContain(
      item.latest_version.sha256
    );
    expect(wrapper.find('[data-audio-asset-file]').exists()).toBe(false);
    expect(wrapper.find('[data-audio-source-capture]').exists()).toBe(false);
    expect(wrapper.find('[data-audio-asset-name]').exists()).toBe(true);
    expect(wrapper.get('[data-submit]').element.disabled).toBe(true);
    expect(API.duplicateAudioAsset).not.toHaveBeenCalled();
    await wrapper
      .get('[data-audio-asset-name]')
      .setValue('SYNTHETIC copy outside old filter');
    await wrapper.get('[data-review-audio-asset]').setValue(true);
    API.duplicateAudioAsset.mockResolvedValueOnce({
      data: {
        account_id: '1',
        item: {
          ...item,
          id: '45',
          name: 'SYNTHETIC copy outside old filter',
          revision: 'b'.repeat(64),
          latest_version: {
            ...item.latest_version,
            id: '91',
            audio_asset_id: '45',
            number: 1,
          },
        },
        received_version: {
          ...item.latest_version,
          id: '91',
          audio_asset_id: '45',
          number: 1,
        },
      },
    });
    await wrapper.get('[role="dialog"]').trigger('submit');
    await flushPromises();
    expect(wrapper.get('[data-audio-copy-receipt="45"]').exists()).toBe(true);
    await wrapper.get('[data-open-copied-audio]').trigger('click');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: {
        audio_unit: '10',
        audio_parent: undefined,
        audio_file_q: 'SYNTHETIC copy outside old filter',
        audio_file_page: 1,
        audio_file_source: undefined,
        audio_file_format: undefined,
      },
    });
    await wrapper.setProps({
      context: { ...context, capabilities: { configure: false } },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-copy-receipt="45"]').exists()).toBe(false);
  });

  it('names source, format and page size independently of their option contents', async () => {
    const wrapper = fixture();
    await flushPromises();
    [
      ['[data-audio-file-source-filter]', 'SOURCE'],
      ['[data-audio-file-format-filter]', 'FORMAT'],
      ['[data-audio-file-size]', 'PAGE_SIZE'],
    ].forEach(([selector, label]) => {
      const control = wrapper.get(selector);
      const text = wrapper.get(`label[for="${control.attributes('id')}"]`);
      expect(text.text()).toBe(`JRC_CONTACT_CENTER.AUDIO_FILES.${label}`);
      expect(text.element.control).toBe(control.element);
      expect(text.find('option').exists()).toBe(false);
    });
  });

  it.each([
    ['user_upload', 'SOURCE_UPLOAD'],
    ['browser_capture', 'SOURCE_CAPTURE'],
    [undefined, 'UNKNOWN_SOURCE'],
  ])(
    'shows the actual latest-version origin %s in its row without inventing missing provenance',
    async (source, shown) => {
      const item = structuredClone(row);
      item.latest_version.source_kind = source;
      API.audioAssets.mockResolvedValueOnce({
        data: {
          items: [item],
          meta: { page: 1, pages: 1, total: 1 },
          max_upload_bytes: 1000,
        },
      });
      const wrapper = fixture();
      await flushPromises();
      const displayed = wrapper
        .get('[data-audio-asset="44"]')
        .get('[data-audio-file-source="44"]');
      expect(displayed.text()).toContain(
        `JRC_CONTACT_CENTER.AUDIO_FILES.${shown}`
      );
      expect(API.audioAsset).not.toHaveBeenCalled();
    }
  );

  it('applies source and format drafts through the native route while retaining unit and unrelated filters', async () => {
    mocks.route.query = { audio_unit: '10', unrelated: 'preserved' };
    const wrapper = fixture();
    await flushPromises();
    await wrapper
      .get('[data-audio-file-source-filter]')
      .setValue('browser_capture');
    await wrapper.get('[data-audio-file-format-filter]').setValue('audio/ogg');
    await wrapper.get('[data-audio-file-search]').setValue('SYNTHETIC');
    expect(API.audioAssets).toHaveBeenCalledOnce();
    await wrapper.get('form').trigger('submit');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_q: 'SYNTHETIC',
        audio_file_page: 1,
        audio_file_source: 'browser_capture',
        audio_file_format: 'audio/ogg',
      },
    });
  });

  it('requests scoped server filtering before totals and pagination and clears every selected criterion', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_source: 'browser_capture',
      audio_file_format: 'audio/ogg',
      audio_file_q: 'SYNTHETIC',
    };
    const wrapper = fixture();
    await flushPromises();
    expect(API.audioAssets).toHaveBeenCalledWith('1', {
      unit_id: '10',
      folder_id: '',
      q: 'SYNTHETIC',
      page: 1,
      per_page: 20,
      source_kind: 'browser_capture',
      content_type: 'audio/ogg',
    });
    await wrapper.get('nav').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: { ...mocks.route.query, audio_file_page: 2 },
    });
    await wrapper.get('form').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_q: undefined,
        audio_file_source: undefined,
        audio_file_format: undefined,
        audio_file_page: 1,
      },
    });
    expect(wrapper.get('[data-audio-file-source-filter]').element.value).toBe(
      ''
    );
    expect(wrapper.get('[data-audio-file-format-filter]').element.value).toBe(
      ''
    );
  });

  it('discards an earlier unfiltered response after the native source filter changes', async () => {
    let finish;
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = fixture();
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 1, pages: 0, total: 0 },
        max_upload_bytes: 1000,
      },
    });
    mocks.route.query.audio_file_source = 'browser_capture';
    await flushPromises();
    finish({
      data: {
        items: [structuredClone(row)],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ source_kind: 'browser_capture' })
    );
  });

  it('shows a native invalid-filter error without silently requesting or displaying an unfiltered fallback', async () => {
    mocks.route.query.audio_file_source = 'nico';
    API.audioAssets.mockRejectedValueOnce({
      response: {
        status: 422,
        data: { error: 'invalid_institutional_audio_filter' },
      },
    });
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[role="alert"]').text()).toContain(
      'JRC_CONTACT_CENTER.AUDIO_FILES.ERROR'
    );
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenCalledOnce();
  });

  it('keeps common fields across source methods, blocks save while capturing and requires review before the existing native upload', async () => {
    const wrapper = fixture({ AudioCaptureDraft: true });
    await flushPromises();
    await wrapper.get('[data-new-audio-asset]').trigger('click');
    await flushPromises();
    await wrapper
      .get('[data-audio-asset-name]')
      .setValue('SYNTHETIC captured draft');
    await wrapper.get('[data-audio-source-capture]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-audio-asset-name]').element.value).toBe(
      'SYNTHETIC captured draft'
    );
    expect(wrapper.find('[data-audio-asset-file]').exists()).toBe(false);
    const capture = wrapper.findComponent(AudioCaptureDraft);
    capture.vm.$emit('busy', true);
    await flushPromises();
    expect(wrapper.get('[data-submit]').element.disabled).toBe(true);
    capture.vm.$emit('busy', false);
    const file = new File(['SYNTHETIC'.padEnd(60, '0')], 'capture.ogg', {
      type: 'audio/ogg',
    });
    capture.vm.$emit('selected', file);
    await flushPromises();
    expect(wrapper.get('[data-audio-selected-file]').text()).toContain(
      'capture.ogg'
    );
    expect(wrapper.get('[data-submit]').element.disabled).toBe(true);
    await wrapper.get('[data-review-audio-asset]').setValue(true);
    API.receiveAudioAsset.mockResolvedValueOnce({
      data: {
        account_id: '1',
        item: structuredClone(row),
        received_version: {
          ...structuredClone(row.latest_version),
          source_kind: 'browser_capture',
        },
      },
    });
    await wrapper.get('[role="dialog"]').trigger('submit');
    await flushPromises();
    expect(API.receiveAudioAsset).toHaveBeenCalledOnce();
    const [account, body] = API.receiveAudioAsset.mock.calls[0];
    expect(account).toBe('1');
    expect(body.get('source_kind')).toBe('browser_capture');
    expect(body.get('file')).toBe(file);
    expect(body.get('asset[name]')).toBe('SYNTHETIC captured draft');
  });

  it.each([
    [1, '00:00.001'],
    [12000, '00:12'],
    [3600000, '1:00:00'],
  ])(
    'displays the actual verified %i millisecond duration without rounding a short file to zero',
    async (ms, shown) => {
      const item = structuredClone(row);
      item.latest_version.technical_verification = {
        ready: true,
        metadata: { duration_ms: ms },
      };
      API.audioAssets.mockResolvedValueOnce({
        data: {
          items: [item],
          meta: { page: 1, pages: 1, total: 1 },
          max_upload_bytes: 1000,
        },
      });
      const wrapper = fixture();
      await flushPromises();
      expect(wrapper.get('[data-audio-file-duration="44"]').text()).toBe(shown);
      expect(wrapper.get('[data-mobile-audio-file-duration="44"]').text()).toBe(
        shown
      );
    }
  );

  it('does not display a previous duration when the supplied current verification is unavailable', async () => {
    const item = structuredClone(row);
    item.latest_version.technical_verification = {
      ready: false,
      state: 'unavailable',
      metadata: { duration_ms: 12000 },
    };
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [item],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[data-audio-file-duration="44"]').text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.DURATION_UNKNOWN'
    );
    expect(wrapper.text()).not.toContain('00:12');
    expect(wrapper.text()).not.toContain('00:00');
  });

  it('invalidates list and details while a current inspection is uncertain and updates only the matching exact-version receipt', async () => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    await flushPromises();
    const history = wrapper.findComponent(AudioInspectionHistory);
    const source = {
      accountId: '1',
      unitId: '10',
      assetId: '44',
      versionId: '90',
    };
    const proof = {
      id: '99',
      audio_version_id: '90',
      unit_id: '10',
      expected_sha256: row.latest_version.sha256,
      state: 'clean',
      probe_state: 'valid',
      ready: true,
      metadata: { duration_ms: 12000 },
    };
    history.vm.$emit('latest', { ...source, proof });
    await flushPromises();
    expect(wrapper.get('[data-audio-file-duration="44"]').text()).toBe('00:12');
    expect(wrapper.get('[data-audio-details-duration]').text()).toBe('00:12');
    history.vm.$emit('latest', { ...source, proof: null });
    await flushPromises();
    expect(wrapper.get('[data-audio-file-duration="44"]').text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.DURATION_UNKNOWN'
    );
    expect(wrapper.get('[data-audio-details-duration]').text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.DURATION_UNKNOWN'
    );
    history.vm.$emit('latest', {
      ...source,
      proof: { ...proof, metadata: { duration_ms: 1 } },
    });
    await flushPromises();
    expect(wrapper.get('[data-audio-file-duration="44"]').text()).toBe(
      '00:00.001'
    );
    expect(wrapper.get('[data-audio-details-duration]').text()).toBe(
      '00:00.001'
    );
    expect(API.receiveAudioVersion).not.toHaveBeenCalled();
  });

  it.each([
    { accountId: '2', unitId: '10', assetId: '44', versionId: '90' },
    { accountId: '1', unitId: '11', assetId: '44', versionId: '90' },
    { accountId: '1', unitId: '10', assetId: '44', versionId: '91' },
  ])('ignores an observation event from another source: %o', async source => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    await flushPromises();
    wrapper.findComponent(AudioInspectionHistory).vm.$emit('latest', {
      ...source,
      proof: {
        id: '99',
        audio_version_id: '90',
        unit_id: '10',
        expected_sha256: row.latest_version.sha256,
        ready: true,
        metadata: { duration_ms: 12000 },
      },
    });
    await flushPromises();
    expect(wrapper.get('[data-audio-file-duration="44"]').text()).toBe(
      'JRC_CONTACT_CENTER.AUDIO_FILES.DURATION_UNKNOWN'
    );
    expect(wrapper.text()).not.toContain('00:12');
  });

  it('opens current authorized details from the native endpoint and closes without mutating the file', async () => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    await flushPromises();
    expect(API.audioAsset).toHaveBeenCalledWith('1', '44');
    const details = wrapper.get('[data-audio-asset-details]');
    expect(details.text()).toContain(row.name);
    expect(details.text()).toContain(row.latest_version.sha256);
    expect(details.text()).toContain('audio/wav');
    expect(details.find('audio, a[download]').exists()).toBe(false);
    await details.get('[data-close-audio-details]').trigger('click');
    expect(wrapper.find('[data-audio-asset-details]').exists()).toBe(false);
    expect(API.updateAudioAsset).not.toHaveBeenCalled();
    expect(API.receiveAudioVersion).not.toHaveBeenCalled();
  });

  it('ignores a slower previous selection instead of showing one file under another selection', async () => {
    const other = {
      ...row,
      id: '45',
      name: 'SYNTHETIC next selection',
      latest_version: null,
    };
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [row, other],
        meta: { page: 1, pages: 1, total: 2 },
        max_upload_bytes: 1000,
      },
    });
    let resolvePrevious;
    API.audioAsset.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          resolvePrevious = resolve;
        })
    );
    API.audioAsset.mockResolvedValueOnce({
      data: { account_id: '1', item: other },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    await wrapper.get('[data-audio-asset-details-open="45"]').trigger('click');
    await flushPromises();
    expect(wrapper.get('[data-audio-asset-details]').text()).toContain(
      other.name
    );
    resolvePrevious({ data: { account_id: '1', item: row } });
    await flushPromises();
    expect(wrapper.get('[data-audio-asset-details]').text()).toContain(
      other.name
    );
    expect(wrapper.get('[data-audio-asset-details]').text()).not.toContain(
      row.name
    );
  });

  it('forgets an outstanding details request after a native unit change', async () => {
    let resolve;
    API.audioAsset.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 1, pages: 0, total: 0 },
        max_upload_bytes: 1000,
      },
    });
    await wrapper.setProps({ unitId: '11' });
    resolve({ data: { account_id: '1', item: row } });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset-details]').exists()).toBe(false);
  });

  it('withholds details and clears private rows when current server authority is denied', async () => {
    API.audioAsset.mockRejectedValueOnce({ response: { status: 403 } });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-audio-asset-details]').exists()).toBe(false);
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(wrapper.emitted('denied')).toHaveLength(1);
  });

  it('does not display details returned for another account or unit', async () => {
    API.audioAsset.mockResolvedValueOnce({
      data: { account_id: '2', item: { ...row, unit_id: '11' } },
    });
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-details-open="44"]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-audio-asset-details]').exists()).toBe(false);
    expect(wrapper.find('[role="alert"]').text()).toContain(
      'JRC_CONTACT_CENTER.AUDIO_FILES.ERROR'
    );
  });

  it('returns to the last real page after a move removes the final row without discarding folder or search context', async () => {
    mocks.route.query = {
      audio_file_page: '2',
      audio_file_q: 'SYNTHETIC',
      audio_parent: '88',
    };
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 2, pages: 1, total: 5 },
        max_upload_bytes: 1000,
      },
    });
    fixture();
    await flushPromises();
    expect(mocks.replace).toHaveBeenCalledWith({
      query: { ...mocks.route.query, audio_file_page: 1 },
    });
    expect(API.audioAssets).toHaveBeenCalledOnce();
  });
  it('renders explicit quarantine and actual file metadata without a preview, download, publication or invented duration', async () => {
    const wrapper = fixture();
    await flushPromises();
    expect(API.audioAssets).toHaveBeenCalledWith('1', {
      unit_id: '10',
      folder_id: '',
      q: '',
      page: 1,
      per_page: 20,
    });
    expect(wrapper.text()).toContain(row.name);
    expect(wrapper.text()).toContain('JRC_CONTACT_CENTER.AUDIO_FILES.PRIVATE');
    expect(wrapper.findAll('audio, video, a[download]')).toHaveLength(0);
    expect(wrapper.text()).not.toContain('00:00');
    expect(wrapper.text()).toContain('SYNTHETIC.wav');
  });

  it('preserves the other native route filters while paginating and clearing the current file query', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_parent: '88',
      audio_file_q: 'SYNTHETIC',
      unrelated: 'preserved',
    };
    const wrapper = fixture();
    await flushPromises();
    const nav = wrapper.get('nav');
    await nav.findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenCalledWith({
      query: { ...mocks.route.query, audio_file_page: 2 },
    });
    await wrapper.get('form').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_page: 1,
        audio_file_q: undefined,
      },
    });
  });

  it('opens an authorized record afresh and persists a reviewed metadata edit using native CAS', async () => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-edit-audio-asset="44"]').trigger('click');
    await flushPromises();
    await wrapper.get('[data-audio-asset-name]').setValue('SYNTHETIC renamed');
    await wrapper.get('[data-review-audio-asset]').setValue(true);
    await wrapper.get('[role="dialog"]').trigger('submit');
    await flushPromises();
    expect(API.audioAsset).toHaveBeenCalledWith('1', '44');
    expect(API.updateAudioAsset).toHaveBeenCalledWith(
      '1',
      '44',
      expect.objectContaining({ name: 'SYNTHETIC renamed' }),
      { expected_revision: row.revision }
    );
    expect(API.receiveAudioAsset).not.toHaveBeenCalled();
    expect(wrapper.find('[data-audio-asset-editor]').exists()).toBe(false);
  });

  it('loads actual scoped immutable history and forgets every private item when history access is denied', async () => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-asset-history="44"]').trigger('click');
    await flushPromises();
    expect(API.audioVersions).toHaveBeenCalledWith('1', '44', {
      page: 1,
      per_page: 10,
    });
    expect(wrapper.get('[data-audio-version="2"]').text()).toContain(
      'f'.repeat(64)
    );
    API.audioVersions.mockRejectedValueOnce({ response: { status: 403 } });
    await wrapper.get('[data-audio-asset-history="44"]').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-audio-version-history]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain(row.name);
    expect(wrapper.find('[data-audio-asset-editor]').exists()).toBe(false);
  });

  it('discards a delayed list belonging to an old native unit', async () => {
    let resolve;
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const wrapper = fixture();
    await wrapper.setProps({ unitId: '11' });
    await flushPromises();
    resolve({
      data: {
        items: [{ ...row, name: 'SYNTHETIC stale private item' }],
        meta: { total: 1, pages: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.text()).not.toContain('SYNTHETIC stale private item');
    expect(API.audioAssets).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ unit_id: '11' })
    );
  });

  it('closes a private draft after a profile change and does not infer configuration permission from a recording role', async () => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-edit-audio-asset="44"]').trigger('click');
    await flushPromises();
    API.audioAssets.mockRejectedValueOnce({ response: { status: 401 } });
    mocks.user.value.accounts[0].permissions = [
      'jrc_contact_center_recordings_listen',
    ];
    await wrapper.setProps({
      context: { ...context, capabilities: { configure: false } },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset-editor]').exists()).toBe(false);
    expect(wrapper.find('[data-new-audio-asset]').exists()).toBe(false);
    expect(wrapper.text()).not.toContain(row.name);
    expect(API.updateAudioAsset).not.toHaveBeenCalled();
  });

  it('restores actual institutional usage from the route and sends it with current unit folder and version filters', async () => {
    const actualUsage = 'SYNTHETIC saved usage <script>not markup</script>';
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [{ ...structuredClone(row), purpose: actualUsage }],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    mocks.route.query = {
      audio_unit: '10',
      audio_file_purpose: 'SYNTHETIC URA',
      audio_file_source: 'browser_capture',
      audio_file_format: 'audio/ogg',
    };
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[data-audio-file-purpose-filter]').element.value).toBe(
      'SYNTHETIC URA'
    );
    expect(API.audioAssets).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({
        unit_id: '10',
        folder_id: '',
        purpose: 'SYNTHETIC URA',
        source_kind: 'browser_capture',
        content_type: 'audio/ogg',
      })
    );
    expect(
      wrapper.get('[data-audio-file-purpose-filter]').attributes('maxlength')
    ).toBe('160');
    const savedUsage = wrapper.get('[data-audio-asset-purpose-summary]');
    expect(savedUsage.text()).toContain(actualUsage);
    expect(savedUsage.find('script').exists()).toBe(false);
  });

  it('applies the user usage term through native URL filters and resets pagination without dropping other context', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_page: 2,
      audio_file_q: 'SYNTHETIC',
      audio_file_source: 'user_upload',
      keep_context: 'owned',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-file-purpose-filter]').setValue('URA');
    await wrapper.get('form').trigger('submit');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_q: 'SYNTHETIC',
        audio_file_source: 'user_upload',
        audio_file_purpose: 'URA',
        audio_file_page: 1,
      },
    });
  });

  it('removes an applied institutional usage filter together with the native criteria while preserving unit context', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_purpose: 'URA',
      audio_file_q: 'SYNTHETIC',
      keep_context: 'owned',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('form').findAll('button')[1].trigger('click');
    expect(wrapper.get('[data-audio-file-purpose-filter]').element.value).toBe(
      ''
    );
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_q: undefined,
        audio_file_purpose: undefined,
        audio_file_page: 1,
      },
    });
  });

  it('does not restore a stale unfiltered audio selection after the usage query changes', async () => {
    let finish;
    API.audioAssets.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const wrapper = fixture();
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 1, pages: 0, total: 0 },
        max_upload_bytes: 1000,
      },
    });
    mocks.route.query.audio_file_purpose = 'URA';
    await flushPromises();
    finish({
      data: {
        items: [structuredClone(row)],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    await flushPromises();
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(API.audioAssets).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ purpose: 'URA' })
    );
  });
});

it('opens the existing native recorder directly without uploading or implicitly starting a recording', async () => {
  const wrapper = fixture({ AudioCaptureDraft: true });
  await flushPromises();
  await wrapper.get('[data-new-audio-capture]').trigger('click');
  await flushPromises();
  expect(wrapper.find('[role="dialog"]').exists()).toBe(true);
  expect(wrapper.findComponent(AudioCaptureDraft).exists()).toBe(true);
  expect(wrapper.find('[data-audio-asset-file]').exists()).toBe(false);
  expect(wrapper.get('[data-submit]').element.disabled).toBe(true);
  expect(API.receiveAudioAsset).not.toHaveBeenCalled();
});
it('keeps explicit review and browser origin when the direct recorder uses the same native upload', async () => {
  const wrapper = fixture({ AudioCaptureDraft: true });
  await flushPromises();
  await wrapper.get('[data-new-audio-capture]').trigger('click');
  await flushPromises();
  await wrapper
    .get('[data-audio-asset-name]')
    .setValue('SYNTHETIC direct capture');
  const file = new File(['SYNTHETIC'.padEnd(60, '0')], 'direct.ogg', {
    type: 'audio/ogg',
  });
  wrapper.findComponent(AudioCaptureDraft).vm.$emit('selected', file);
  await flushPromises();
  expect(wrapper.get('[data-submit]').element.disabled).toBe(true);
  await wrapper.get('[data-review-audio-asset]').setValue(true);
  API.receiveAudioAsset.mockResolvedValueOnce({
    data: {
      account_id: '1',
      item: structuredClone(row),
      received_version: {
        ...structuredClone(row.latest_version),
        source_kind: 'browser_capture',
      },
    },
  });
  await wrapper.get('[role="dialog"]').trigger('submit');
  await flushPromises();
  expect(API.receiveAudioAsset).toHaveBeenCalledOnce();
  const [account, body] = API.receiveAudioAsset.mock.calls[0];
  expect(account).toBe('1');
  expect(body.get('source_kind')).toBe('browser_capture');
  expect(body.get('unit_id')).toBe('10');
  expect(body.get('file')).toBe(file);
});
it('keeps the direct recorder unavailable before native upload limits finish loading', async () => {
  API.audioAssets.mockImplementationOnce(() => new Promise(() => {}));
  const wrapper = fixture({ AudioCaptureDraft: true });
  await flushPromises();
  expect(wrapper.get('[data-new-audio-capture]').element.disabled).toBe(true);
  await wrapper.get('[data-new-audio-capture]').trigger('click');
  expect(wrapper.find('[role="dialog"]').exists()).toBe(false);
  expect(API.receiveAudioAsset).not.toHaveBeenCalled();
});
it('removes the direct recording action when current configuration authority is withdrawn', async () => {
  const wrapper = fixture({ AudioCaptureDraft: true });
  await flushPromises();
  expect(wrapper.find('[data-new-audio-capture]').exists()).toBe(true);
  await wrapper.setProps({
    context: { ...context, capabilities: { configure: false } },
  });
  await flushPromises();
  expect(wrapper.find('[data-new-audio-capture]').exists()).toBe(false);
  expect(wrapper.find('[role="dialog"]').exists()).toBe(false);
  expect(API.receiveAudioAsset).not.toHaveBeenCalled();
});
it('does not retain the opened direct recorder after a native operational unit switch', async () => {
  const wrapper = fixture({ AudioCaptureDraft: true });
  await flushPromises();
  const opening = wrapper.get('[data-new-audio-capture]').trigger('click');
  API.audioAssets.mockResolvedValueOnce({
    data: {
      items: [],
      meta: { page: 1, pages: 0, total: 0 },
      max_upload_bytes: 1000,
      archive_limits: { max_entries: 20, max_bytes: 1000 },
    },
  });
  await wrapper.setProps({ unitId: '11' });
  await opening;
  await flushPromises();
  expect(wrapper.find('[role="dialog"]').exists()).toBe(false);
  expect(wrapper.findComponent(AudioCaptureDraft).exists()).toBe(false);
  expect(API.receiveAudioAsset).not.toHaveBeenCalled();
});

describe('catalogue-only retirement and preserved native audio history', () => {
  it('offers the reviewed action only in the current authorized catalogue and refreshes after its receipt', async () => {
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.findComponent(AudioCatalogRetirementDialog).exists()).toBe(
      false
    );
    await wrapper.get('[data-retire-audio-asset="44"]').trigger('click');
    const dialog = wrapper.getComponent(AudioCatalogRetirementDialog);
    expect(dialog.props()).toEqual(
      expect.objectContaining({
        accountId: '1',
        unitId: '10',
        canManage: true,
        asset: expect.objectContaining({ id: '44' }),
      })
    );
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 1, pages: 0, total: 0 },
        max_upload_bytes: 1000,
      },
    });
    dialog.vm.$emit('saved', { ...row, catalog_state: 'retired' });
    dialog.vm.$emit('close');
    await flushPromises();
    expect(API.audioAssets).toHaveBeenCalledTimes(2);
    expect(wrapper.find('[data-audio-asset="44"]').exists()).toBe(false);
    expect(wrapper.findComponent(AudioCatalogRetirementDialog).exists()).toBe(
      false
    );
    expect(API.receiveAudioVersion).not.toHaveBeenCalled();
  });

  it('restores the retired catalogue filter through the existing URL and retains history without new-use actions', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_catalog_state: 'retired',
    };
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [{ ...row, catalog_state: 'retired' }],
        meta: { page: 1, pages: 1, total: 1 },
        max_upload_bytes: 1000,
      },
    });
    const wrapper = fixture();
    await flushPromises();
    expect(wrapper.get('[data-audio-file-catalog-state]').element.value).toBe(
      'retired'
    );
    expect(API.audioAssets).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({ unit_id: '10', catalog_state: 'retired' })
    );
    expect(wrapper.find('[data-audio-asset-history="44"]').exists()).toBe(true);
    expect(wrapper.find('[data-preview-audio-asset="44"]').exists()).toBe(true);
    ['edit', 'replace', 'copy', 'retire'].forEach(action => {
      expect(
        wrapper.find('[data-' + action + '-audio-asset="44"]').exists()
      ).toBe(false);
    });
    expect(wrapper.find('[data-audio-catalog-retired]').exists()).toBe(true);
  });

  it('applies and clears the catalogue filter without dropping unrelated account or unit query context', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_page: 2,
      keep: 'native context',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-audio-file-catalog-state]').setValue('retired');
    await wrapper.get('form').trigger('submit');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_catalog_state: 'retired',
        audio_file_q: undefined,
        audio_file_page: 1,
      },
    });
    mocks.route.query.audio_file_catalog_state = 'retired';
    await flushPromises();
    await wrapper.get('form').findAll('button')[1].trigger('click');
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: {
        ...mocks.route.query,
        audio_file_catalog_state: undefined,
        audio_file_q: undefined,
        audio_file_page: 1,
      },
    });
    expect(wrapper.get('[data-audio-file-catalog-state]').element.value).toBe(
      'active'
    );
  });

  it('withdraws the reviewed retirement dialog when authority or the actor changes', async () => {
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-retire-audio-asset="44"]').trigger('click');
    expect(wrapper.findComponent(AudioCatalogRetirementDialog).exists()).toBe(
      true
    );
    await wrapper.setProps({
      context: { capabilities: { configure: false }, units: [] },
    });
    await flushPromises();
    expect(wrapper.findComponent(AudioCatalogRetirementDialog).exists()).toBe(
      false
    );
    expect(wrapper.find('[data-retire-audio-asset="44"]').exists()).toBe(false);
  });

  it('uses the existing last-page correction when retirement removes the last visible catalogue row', async () => {
    mocks.route.query = {
      audio_unit: '10',
      audio_file_page: 2,
      keep: 'preserved',
    };
    const wrapper = fixture();
    await flushPromises();
    await wrapper.get('[data-retire-audio-asset="44"]').trigger('click');
    API.audioAssets.mockResolvedValueOnce({
      data: {
        items: [],
        meta: { page: 2, pages: 1, total: 20 },
        max_upload_bytes: 1000,
      },
    });
    wrapper.getComponent(AudioCatalogRetirementDialog).vm.$emit('saved');
    await flushPromises();
    expect(mocks.replace).toHaveBeenLastCalledWith({
      query: { ...mocks.route.query, audio_file_page: 1 },
    });
  });
});

it('passes only the explicitly checked same-unit organization selection into the shared retirement review', async () => {
  API.audioAssets.mockResolvedValueOnce({
    data: {
      items: [structuredClone(row)],
      meta: { page: 1, pages: 1, total: 1 },
      max_upload_bytes: 1000,
      archive_limits: { max_entries: 20, max_bytes: 1000 },
      move_limits: { max_entries: 20 },
    },
  });
  const wrapper = fixture();
  await flushPromises();
  await wrapper.get('[data-audio-selection-purpose]').setValue('organize');
  await flushPromises();
  expect(
    wrapper.get('[data-retire-selected-audio-assets]').element.disabled
  ).toBe(true);
  await wrapper.get('[data-audio-archive-select="44"]').setValue(true);
  await wrapper.get('[data-retire-selected-audio-assets]').trigger('click');
  const dialog = wrapper.getComponent(AudioCatalogRetirementDialog);
  expect(dialog.props('asset')).toBeNull();
  expect(dialog.props('selection')).toEqual([
    expect.objectContaining({ assetId: '44' }),
  ]);
  expect(dialog.props('unitId')).toBe('10');
  expect(API.receiveAudioVersion).not.toHaveBeenCalled();
});
