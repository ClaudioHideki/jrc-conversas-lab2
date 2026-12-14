import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, h, ref } from 'vue';
import { flushPromises, mount } from '@vue/test-utils';
import API from 'dashboard/api/jrcContactCenter';
import RecordingLinksAPI from '../helpers/recordingInternalShareApi';
import { useScopedRecordings } from './useScopedRecordings';
import RecordingsPage from '../views/RecordingsPage.vue';

vi.mock('../components/RecordingCustomerFilter.vue', () => ({
  default: { template: '<div data-recording-customer-filter-stub />' },
}));

const nativeStore = vi.hoisted(() => ({
  user: undefined,
  routeReplacements: [],
  route: { params: { accountId: '1' }, query: {} },
}));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => nativeStore.user,
}));
vi.mock('vue-router', () => ({
  useRoute: () => nativeStore.route,
  useRouter: () => ({
    replace: vi.fn(value => nativeStore.routeReplacements.push(value)),
  }),
}));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('../helpers/recordingInternalShareApi', async original => ({
  ...(await original()),
  default: { readLink: vi.fn() },
}));

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: {
    context: vi.fn(),
    recordings: vi.fn(),
    recordingQualityReport: vi.fn(),
    recording: vi.fn(),
    recordingBytes: vi.fn(),
    recordingReproduction: vi.fn(),
    units: vi.fn(),
    queues: vi.fn(),
    recordingAttendants: vi.fn(),
    administrativeList: vi.fn(),
  },
}));
const wrappers = [];
const row = {
  id: 11,
  call_session_id: '7',
  unique_id: 'SYNTHETIC call',
  recording_state: 'requestable',
};
const context = () => ({
  data: {
    account_id: '1',
    capabilities: {
      recordings_view: true,
      recordings_listen: true,
      recordings_download: false,
    },
  },
});
const page = (items = [row]) => ({
  data: {
    account_id: '1',
    items,
    meta: { page: 1, per_page: 20, pages: 3, total: 41 },
    period: {
      from: '2026-11-20',
      to: '2026-11-26',
      timezone: 'America/Sao_Paulo',
    },
  },
});
const bytes = () => ({
  data: new Blob(['SYNTHETIC audio bytes'], { type: 'audio/wav' }),
  headers: {
    'x-jrc-recording-account': '1',
    'x-jrc-recording-id': '11',
    'x-jrc-recording-call': '7',
    'x-jrc-recording-revision': 'a'.repeat(64),
    'x-jrc-recording-content-sha256': 'b'.repeat(64),
  },
});
const fixture = (initialQuery = {}) => {
  const accountId = ref('1');
  const actorScope = ref('synthetic-agent');
  const routeQuery = ref({ preserved_other_module: 'yes', ...initialQuery });
  const replaceQuery = async value => {
    routeQuery.value = value;
  };
  let state;
  const wrapper = mount(
    defineComponent({
      setup() {
        state = useScopedRecordings({
          accountId,
          actorScope,
          routeQuery,
          replaceQuery,
        });
        return () => h('div');
      },
    })
  );
  wrappers.push(wrapper);
  return { wrapper, state, accountId, actorScope, routeQuery };
};
beforeEach(() => {
  vi.clearAllMocks();
  nativeStore.routeReplacements = [];
  API.context.mockResolvedValue(context());
  API.recordingAttendants.mockResolvedValue({
    data: { items: [], meta: { pages: 1 } },
  });
  API.administrativeList.mockResolvedValue({
    data: { items: [], meta: { pages: 1 } },
  });
  API.recordings.mockResolvedValue(page());
  API.recording.mockResolvedValue({
    data: { account_id: '1', item: { ...row } },
  });
  RecordingLinksAPI.readLink.mockResolvedValue({
    data: { account_id: '1', item: { ...row } },
  });
  API.recordingBytes.mockResolvedValue(bytes());
  vi.stubGlobal('crypto', {
    randomUUID: vi.fn(() => '11111111-1111-4111-8111-111111111111'),
  });
  API.recordingReproduction.mockImplementation(
    async (account, recording, body) => ({
      data: {
        account_id: account,
        recording_id: recording,
        request_id: body.request_id,
        logged: true,
      },
    })
  );
  const Original = URL;
  vi.stubGlobal(
    'URL',
    class extends Original {
      static createObjectURL = vi.fn(() => 'blob:synthetic-recording');

      static revokeObjectURL = vi.fn();
    }
  );
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
});
afterEach(() => {
  wrappers.splice(0).forEach(wrapper => wrapper.unmount());
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

// Boundary-mocked Vue checks, not provider, Rails or browser acceptance.
describe('current-scope recording browser state', () => {
  it('opens an authorized recording outside the current page through a reauthorized exact deep link without requiring share or playing media', async () => {
    const viewer = context();
    viewer.data.capabilities = {
      recordings_view: true,
      recordings_listen: false,
      recordings_download: false,
      recordings_share: false,
    };
    API.context.mockResolvedValue(viewer);
    API.recordings.mockResolvedValue(page([]));
    const { state } = fixture({ recording_id: '11', call_session_id: '7' });
    await flushPromises();
    expect(RecordingLinksAPI.readLink).toHaveBeenCalledExactlyOnceWith(
      '1',
      '11',
      '7'
    );
    expect(state.selected.value).toEqual(row);
    expect(state.items.value).toEqual([]);
    expect(API.recording).not.toHaveBeenCalled();
    expect(API.recordingBytes).not.toHaveBeenCalled();
    expect(API.recordingReproduction).not.toHaveBeenCalled();
  });

  it.each([
    { recording_id: '11' },
    { recording_id: '01', call_session_id: '7' },
    { recording_id: ['11'], call_session_id: '7' },
    { recording_id: '11', call_session_id: ['7'] },
    { recording_id: '9223372036854775808', call_session_id: '7' },
  ])(
    'rejects an invalid or incomplete deep link %j before requesting metadata',
    async query => {
      const { state } = fixture(query);
      await flushPromises();
      expect(state.error.value).toBe('INVALID_LINK');
      expect(state.selected.value).toBeNull();
      expect(RecordingLinksAPI.readLink).not.toHaveBeenCalled();
      expect(API.context).not.toHaveBeenCalled();
    }
  );

  it('clears only the internal link when closing while retaining unrelated filters and avoiding automatic replay', async () => {
    const { state, routeQuery } = fixture({
      recording_id: '11',
      call_session_id: '7',
      recordings_q: 'retained',
    });
    await flushPromises();
    await state.close();
    await flushPromises();
    expect(routeQuery.value).toEqual({
      preserved_other_module: 'yes',
      recordings_q: 'retained',
    });
    expect(state.selected.value).toBeNull();
    expect(RecordingLinksAPI.readLink).toHaveBeenCalledTimes(1);
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });

  it('does not disclose a changed link response and allows dismissal back to the scoped list', async () => {
    RecordingLinksAPI.readLink.mockResolvedValueOnce({
      data: { account_id: '1', item: { ...row, call_session_id: '8' } },
    });
    const { state, routeQuery } = fixture({
      recording_id: '11',
      call_session_id: '7',
    });
    await flushPromises();
    expect(state.selected.value).toBeNull();
    expect(state.mediaError.value).toBe('LINK_CHANGED');
    await state.close();
    await flushPromises();
    expect(routeQuery.value).not.toHaveProperty('recording_id');
    expect(state.items.value).toEqual([row]);
  });

  it('honors a server identity conflict before opening details', async () => {
    RecordingLinksAPI.readLink.mockRejectedValueOnce({
      response: { status: 409, data: { error: 'recording_link_changed' } },
    });
    const { state } = fixture({ recording_id: '11', call_session_id: '7' });
    await flushPromises();
    expect(state.selected.value).toBeNull();
    expect(state.mediaError.value).toBe('LINK_CHANGED');
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });

  it('withdraws metadata and capabilities when the recipient is not authorized for the deep-link record', async () => {
    RecordingLinksAPI.readLink.mockRejectedValueOnce({
      response: { status: 403 },
    });
    const { state } = fixture({ recording_id: '11', call_session_id: '7' });
    await flushPromises();
    expect(state.selected.value).toBeNull();
    expect(state.capabilities.value).toEqual({});
    expect(state.error.value).toBe('DENIED');
    expect(API.recordings).not.toHaveBeenCalled();
  });

  it('ignores a delayed link response after the user closes or changes authenticated scope', async () => {
    let resolve;
    RecordingLinksAPI.readLink.mockImplementationOnce(
      () =>
        new Promise(done => {
          resolve = done;
        })
    );
    const { state, actorScope } = fixture({
      recording_id: '11',
      call_session_id: '7',
    });
    await flushPromises();
    RecordingLinksAPI.readLink.mockRejectedValueOnce({
      response: { status: 403 },
    });
    actorScope.value = 'another-native-user';
    await flushPromises();
    resolve({ data: { account_id: '1', item: { ...row } } });
    await flushPromises();
    expect(state.selected.value).toBeNull();
    expect(state.error.value).toBe('DENIED');
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });

  it('uses current native capabilities and scoped server totals instead of fabricated metrics', async () => {
    const { state } = fixture();
    await flushPromises();
    expect(state.items.value).toEqual([row]);
    expect(state.meta.value.total).toBe(41);
    expect(state.period.value.timezone).toBe('America/Sao_Paulo');
    expect(API.recordings).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({ page: 1, per_page: 20 })
    );
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });
  it('does not infer recording authority from an administrator profile or foreign native account response', async () => {
    API.context.mockResolvedValueOnce({
      data: {
        account_id: '1',
        capabilities: { configure: true, administer: true },
      },
    });
    const { state } = fixture();
    await flushPromises();
    expect(state.error.value).toBe('DENIED');
    expect(API.recordings).not.toHaveBeenCalled();
    API.context.mockResolvedValueOnce({
      data: { ...context().data, account_id: '2' },
    });
    await state.load();
    expect(state.error.value).toBe('DENIED');
    expect(API.recordings).not.toHaveBeenCalled();
  });
  it('shows a list failure without converting missing reports into an empty successful result', async () => {
    API.recordings.mockRejectedValueOnce({ response: { status: 503 } });
    const { state } = fixture();
    await flushPromises();
    expect(state.error.value).toBe('ERROR');
    expect(state.items.value).toEqual([]);
    expect(state.period.value).toBeNull();
    API.recordings.mockRejectedValueOnce({
      response: { status: 422, data: { error: 'invalid_recording_range' } },
    });
    await state.load();
    expect(state.error.value).toBe('INVALID_RANGE');
    expect(state.items.value).toEqual([]);
  });
  it('preserves filters on pagination and removes every explicit criterion only when requested', async () => {
    const { state } = fixture();
    await flushPromises();
    state.filters.value = {
      from: '2026-11-01',
      to: '2026-11-15',
      q: 'SYNTHETIC',
      contact_id: '33',
      unit_id: '4',
      queue_id: '5',
      status: 'answered',
      direction: 'inbound',
    };
    await state.apply();
    await flushPromises();
    state.changePage(2);
    await flushPromises();
    expect(API.recordings).toHaveBeenLastCalledWith('1', {
      ...state.filters.value,
      page: 2,
      per_page: 20,
    });
    await state.clearFilters();
    await flushPromises();
    expect(state.page.value).toBe(1);
    expect(API.recordings).toHaveBeenLastCalledWith('1', {
      from: '',
      to: '',
      q: '',
      contact_id: '',
      customer_company_id: '',
      attendant_id: '',
      team_id: '',
      ticket_protocol: '',
      unit_id: '',
      queue_id: '',
      status: '',
      direction: '',
      page: 1,
      per_page: 20,
    });
  });
  it('keeps every filter cleared and waits for fresh authorized data while context and list requests are pending', async () => {
    const { state, routeQuery } = fixture({
      recordings_from: '2026-11-01',
      recordings_to: '2026-11-15',
      recordings_q: 'SYNTHETIC previous filter',
      recordings_contact_id: '33',
      recordings_customer_company_id: '34',
      recordings_attendant_id: '35',
      recordings_team_id: '36',
      recordings_ticket_protocol: '37',
      recordings_unit_id: '4',
      recordings_queue_id: '5',
      recordings_status: 'answered',
      recordings_direction: 'inbound',
      recordings_page: '2',
    });
    await flushPromises();
    API.recording.mockResolvedValueOnce({
      data: { account_id: '1', item: { ...row } },
    });
    await state.select(row);
    expect(state.selected.value.id).toBe(row.id);
    let releaseContext;
    let releaseList;
    API.context.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          releaseContext = resolve;
        })
    );
    API.recordings.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          releaseList = resolve;
        })
    );
    const previousRequests = API.recordings.mock.calls.length;
    await state.clearFilters();
    await flushPromises();
    expect(routeQuery.value).toEqual({ preserved_other_module: 'yes' });
    expect(
      Object.values(state.filters.value).every(value => value === '')
    ).toBe(true);
    expect(state.page.value).toBe(1);
    expect(state.selected.value).toBeNull();
    expect(state.items.value).toEqual([]);
    expect(state.loading.value).toBe(true);
    expect(state.error.value).toBe('');
    expect(API.recordings).toHaveBeenCalledTimes(previousRequests);
    releaseContext(context());
    await flushPromises();
    expect(API.recordings).toHaveBeenLastCalledWith('1', {
      ...state.filters.value,
      page: 1,
      per_page: 20,
    });
    expect(state.loading.value).toBe(true);
    expect(state.items.value).toEqual([]);
    const restored = Array.from({ length: 20 }, (_, index) => ({
      ...row,
      id: String(101 + index),
    }));
    releaseList({
      data: {
        ...page(restored).data,
        meta: { page: 1, per_page: 20, total: 21, pages: 2 },
      },
    });
    await flushPromises();
    expect(state.items.value).toEqual(restored);
    expect(state.items.value).toHaveLength(20);
    expect(state.loading.value).toBe(false);
    expect(state.error.value).toBe('');
    expect(state.filters.value.q).toBe('');
    expect(routeQuery.value).toEqual({ preserved_other_module: 'yes' });
  });

  it('restores the selected native page and criteria from the URL while preserving unrelated navigation context', async () => {
    const { state, routeQuery } = fixture({
      recordings_from: '2026-11-01',
      recordings_to: '2026-11-15',
      recordings_unit_id: '4',
      recordings_contact_id: '33',
      recordings_page: '2',
    });
    await flushPromises();
    expect(API.recordings).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({
        from: '2026-11-01',
        to: '2026-11-15',
        unit_id: '4',
        contact_id: '33',
        page: 2,
      })
    );
    await state.clearFilters();
    await flushPromises();
    expect(routeQuery.value).toEqual({ preserved_other_module: 'yes' });
    expect(state.page.value).toBe(1);
  });

  it('restores native result and direction from the URL, preserves both across pages and removes them explicitly', async () => {
    const { state, routeQuery } = fixture({
      recordings_status: 'answered',
      recordings_direction: 'inbound',
      recordings_page: '2',
    });
    await flushPromises();
    expect(API.recordings).toHaveBeenCalledWith(
      '1',
      expect.objectContaining({
        status: 'answered',
        direction: 'inbound',
        page: 2,
      })
    );
    state.changePage(1);
    await flushPromises();
    expect(routeQuery.value).toMatchObject({
      recordings_status: 'answered',
      recordings_direction: 'inbound',
    });
    await state.clearFilters();
    await flushPromises();
    expect(routeQuery.value).toEqual({ preserved_other_module: 'yes' });
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ status: '', direction: '', page: 1 })
    );
  });

  it.each([
    { recordings_status: ['answered', 'unanswered'] },
    { recordings_direction: ['inbound', 'outbound'] },
    { recordings_status: { value: 'answered' } },
    { recordings_direction: { value: 'inbound' } },
  ])(
    'does not query a wider list for non-scalar result/direction criteria %j',
    async query => {
      const { state } = fixture(query);
      await flushPromises();
      expect(state.error.value).toBe('ERROR');
      expect(state.items.value).toEqual([]);
      expect(API.recordings).not.toHaveBeenCalled();
    }
  );

  it('rejects ambiguous multi-valued recording URL criteria instead of silently querying a broader list', async () => {
    const { state } = fixture({ recordings_unit_id: ['4', '5'] });
    await flushPromises();
    expect(state.error.value).toBe('ERROR');
    expect(state.items.value).toEqual([]);
    expect(API.context).not.toHaveBeenCalled();
    expect(API.recordings).not.toHaveBeenCalled();
  });

  it('does not restore a slower earlier list after account switching', async () => {
    let finish;
    API.recordings.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const { state, accountId } = fixture();
    await flushPromises();
    API.context.mockResolvedValueOnce({
      data: { ...context().data, account_id: '2' },
    });
    API.recordings.mockResolvedValueOnce({
      data: { ...page([]).data, account_id: '2' },
    });
    accountId.value = '2';
    await flushPromises();
    finish(page());
    await flushPromises();
    expect(state.items.value).toEqual([]);
    expect(state.error.value).toBe('');
  });
  it('fetches current detail metadata before offering media without requesting bytes implicitly', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    expect(API.recording).toHaveBeenCalledWith('1', 11);
    expect(state.selected.value).toEqual(row);
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });
  it('rejects a changed call identity under the same displayed recording identifier', async () => {
    API.recording.mockResolvedValueOnce({
      data: { account_id: '1', item: { ...row, call_session_id: '8' } },
    });
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    expect(state.selected.value).toBeNull();
    expect(state.mediaError.value).toBe('ERROR');
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });
  it('binds media to exact account recording and call headers before making a local blob URL', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    expect(API.recordingBytes).toHaveBeenCalledWith(
      '1',
      11,
      'playback',
      expect.any(AbortSignal)
    );
    expect(state.url.value).toBe('blob:synthetic-recording');
    expect(state.mediaHash.value).toBe('b'.repeat(64));
    expect(URL.createObjectURL).toHaveBeenCalledOnce();
    state.close();
    expect(state.mediaHash.value).toBe('');
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(
      'blob:synthetic-recording'
    );
  });
  it('rejects successful HTTP bytes from another scope instead of displaying or downloading them', async () => {
    const response = bytes();
    response.headers['x-jrc-recording-account'] = '2';
    API.recordingBytes.mockResolvedValueOnce(response);
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    expect(state.url.value).toBe('');
    expect(URL.createObjectURL).not.toHaveBeenCalled();
    expect(state.mediaError.value).toBe('MEDIA_ERROR');
    expect(state.selected.value).toEqual(row);
  });
  it('keeps existing media playable without claiming timing identity when an older response has no content digest', async () => {
    const response = bytes();
    delete response.headers['x-jrc-recording-content-sha256'];
    API.recordingBytes.mockResolvedValueOnce(response);
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    expect(state.url.value).toBe('blob:synthetic-recording');
    expect(state.mediaHash.value).toBe('');
    expect(state.mediaError.value).toBe('');
  });
  it('rejects a malformed supplied content digest before creating a local media URL', async () => {
    const response = bytes();
    response.headers['x-jrc-recording-content-sha256'] = 'not-an-audio-digest';
    API.recordingBytes.mockResolvedValueOnce(response);
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    expect(state.url.value).toBe('');
    expect(state.mediaHash.value).toBe('');
    expect(state.mediaError.value).toBe('MEDIA_ERROR');
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });
  it('keeps the selected metadata for a recoverable media failure without inventing a successful player', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    expect(state.url.value).toBe('blob:synthetic-recording');
    API.recordingBytes.mockRejectedValueOnce({ response: { status: 504 } });
    await state.bytes('playback');
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(
      'blob:synthetic-recording'
    );
    expect(state.selected.value).toEqual(row);
    expect(state.url.value).toBe('');
    expect(state.mediaError.value).toBe('MEDIA_ERROR');
  });
  it('rejects an unrelated download filename even when the returned account and call headers match', async () => {
    const reply = bytes();
    reply.headers['content-disposition'] =
      'attachment; filename="call-999.wav"';
    API.recordingBytes.mockResolvedValueOnce(reply);
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    state.capabilities.value.recordings_download = true;
    await state.bytes('download');
    expect(HTMLAnchorElement.prototype.click).not.toHaveBeenCalled();
    expect(URL.createObjectURL).not.toHaveBeenCalled();
    expect(state.mediaError.value).toBe('MEDIA_ERROR');
    expect(state.selected.value).toEqual(row);
  });

  it('uses the separate freshly authorized download endpoint and never treats listen authority as download', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('download');
    expect(API.recordingBytes).not.toHaveBeenCalled();
    state.capabilities.value = {
      ...state.capabilities.value,
      recordings_download: true,
    };
    const download = bytes();
    download.headers['content-disposition'] =
      'attachment; filename="call-11.wav"';
    API.recordingBytes.mockResolvedValueOnce(download);
    await state.bytes('download');
    expect(API.recordingBytes).toHaveBeenCalledWith(
      '1',
      11,
      'download',
      expect.any(AbortSignal)
    );
    expect(HTMLAnchorElement.prototype.click).toHaveBeenCalledOnce();
    expect(state.url.value).toBe('');
  });
  it('withdraws private media synchronously on a profile change and rejects a delayed byte response', async () => {
    let finish;
    API.recordingBytes.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const { state, actorScope } = fixture();
    await flushPromises();
    await state.select(row);
    const pending = state.bytes('playback');
    actorScope.value = 'synthetic-revoked-profile';
    expect(state.selected.value).toBeNull();
    expect(state.items.value).toEqual([]);
    finish(bytes());
    await pending;
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });
  it('forgets the old selection and bytes when current server permission is denied', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    API.recordingBytes.mockRejectedValueOnce({ response: { status: 403 } });
    await state.bytes('playback');
    expect(state.selected.value).toBeNull();
    expect(state.url.value).toBe('');
    expect(state.items.value).toEqual([]);
    expect(state.error.value).toBe('DENIED');
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(
      'blob:synthetic-recording'
    );
  });

  it('discards native unit and queue labels from the previous profile in the actual recording page', async () => {
    nativeStore.user = ref({
      id: 7,
      accounts: [
        {
          id: 1,
          role: 'agent',
          contact_center_eligible: true,
          permissions: [
            'jrc_contact_center_recordings_view',
            'jrc_contact_center_recordings_listen',
          ],
        },
      ],
    });
    API.units.mockResolvedValue({
      data: {
        items: [{ id: 21, name: 'SYNTHETIC previously covered unit' }],
        meta: { pages: 1 },
      },
    });
    API.queues.mockResolvedValue({
      data: {
        items: [{ id: 31, name: 'SYNTHETIC previously covered queue' }],
        meta: { pages: 1 },
      },
    });
    const currentPage = page();
    currentPage.data.archive_limits = {
      max_entries: 20,
      max_bytes: 40 * 1024 ** 2,
    };
    API.recordings.mockResolvedValue(currentPage);
    const wrapper = mount(RecordingsPage, {
      global: { stubs: { Icon: true, CallRecordingPlayer: true } },
    });
    wrappers.push(wrapper);
    await flushPromises();
    expect(wrapper.text()).toContain('SYNTHETIC previously covered unit');
    expect(wrapper.text()).toContain('SYNTHETIC previously covered queue');
    expect(wrapper.find('[data-recording-archive-open]').exists()).toBe(false);
    expect(
      document.querySelector('[data-recording-archive-dialog]')
    ).toBeNull();
    API.units.mockRejectedValue({ response: { status: 403 } });
    API.queues.mockRejectedValue({ response: { status: 403 } });
    API.recordings.mockResolvedValue(page([]));
    nativeStore.user.value = {
      id: 7,
      accounts: [
        {
          id: 1,
          role: 'agent',
          contact_center_eligible: true,
          permissions: ['jrc_contact_center_recordings_view'],
        },
      ],
    };
    await flushPromises();
    expect(API.units).toHaveBeenCalledTimes(2);
    expect(API.queues).toHaveBeenCalledTimes(2);
    expect(wrapper.text()).not.toContain('SYNTHETIC previously covered unit');
    expect(wrapper.text()).not.toContain('SYNTHETIC previously covered queue');
    expect(
      wrapper
        .findAll('[data-acw-rule-target] select option')
        .map(option => option.attributes('value'))
    ).toEqual(['', '', '']);
  });
  it('keeps a usable previous-page action when authorized results shrink below the bookmarked page', async () => {
    nativeStore.user = ref({ id: 7, accounts: [] });
    nativeStore.route = {
      params: { accountId: '1' },
      query: { recordings_page: '2' },
    };
    const empty = page([]);
    empty.data.meta = { page: 2, pages: 1, per_page: 20, total: 20 };
    API.recordings.mockResolvedValue(empty);
    API.units.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    API.queues.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    const wrapper = mount(RecordingsPage, {
      global: { stubs: { Icon: true } },
    });
    wrappers.push(wrapper);
    await flushPromises();
    const navigation = wrapper.get('nav');
    const buttons = navigation.findAll('button');
    expect(buttons[0].text()).toBe('JRC_CONTACT_CENTER.RECORDINGS.PREVIOUS');
    expect(buttons[0].element.disabled).toBe(false);
    expect(buttons[1].element.disabled).toBe(true);
    await buttons[0].trigger('click');
    expect(nativeStore.routeReplacements).toEqual([{ query: {} }]);
  });
  it('records each actual playback start with a distinct key and the current media source revision', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    crypto.randomUUID.mockReturnValueOnce(
      '11111111-1111-4111-8111-111111111111'
    );
    crypto.randomUUID.mockReturnValueOnce(
      '22222222-2222-4222-8222-222222222222'
    );
    await state.authorizePlayback();
    await state.authorizePlayback();
    expect(API.recordingReproduction).toHaveBeenCalledTimes(2);
    expect(
      API.recordingReproduction.mock.calls.map(call => call[2].request_id)
    ).toEqual([
      '11111111-1111-4111-8111-111111111111',
      '22222222-2222-4222-8222-222222222222',
    ]);
    expect(
      API.recordingReproduction.mock.calls.every(
        call =>
          call[0] === '1' &&
          call[1] === '11' &&
          call[2].source_revision === 'a'.repeat(64)
      )
    ).toBe(true);
    expect(state.url.value).toBe('blob:synthetic-recording');
  });

  it('withdraws playable bytes and shows an explicit error when the required audit cannot be persisted', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    API.recordingReproduction.mockRejectedValueOnce({
      response: { status: 500 },
    });
    await state.authorizePlayback();
    expect(state.url.value).toBe('');
    expect(state.selected.value).toEqual(row);
    expect(state.mediaError.value).toBe('MEDIA_AUDIT_ERROR');
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(
      'blob:synthetic-recording'
    );
  });

  it('withdraws the former recording and metadata when listening authorization is revoked after byte delivery', async () => {
    const { state } = fixture();
    await flushPromises();
    await state.select(row);
    await state.bytes('playback');
    API.recordingReproduction.mockRejectedValueOnce({
      response: { status: 401 },
    });
    await state.authorizePlayback();
    expect(state.url.value).toBe('');
    expect(state.selected.value).toBeNull();
    expect(state.items.value).toEqual([]);
    expect(state.error.value).toBe('DENIED');
  });
  it('renders one semantic recording table with the native authorized rows and explicit metadata columns', async () => {
    nativeStore.user = ref({ id: 7, accounts: [] });
    nativeStore.route = { params: { accountId: '1' }, query: {} };
    API.units.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    API.queues.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    API.recordings.mockResolvedValue(
      page([
        { ...row, attendant: { id: '17', name: 'SYNTHETIC last attendant' } },
      ])
    );
    const wrapper = mount(RecordingsPage, {
      global: { stubs: { Icon: true } },
    });
    wrappers.push(wrapper);
    await flushPromises();
    const table = wrapper.get('[data-recordings-table]');
    expect(table.element.tagName).toBe('TABLE');
    expect(table.findAll('thead th[scope="col"]')).toHaveLength(8);
    expect(table.findAll('[data-recording-row]')).toHaveLength(1);
    expect(
      table.get('[data-recording-row]').attributes('data-recording-row')
    ).toBe(String(row.id));
    expect(table.text()).not.toContain('recording_reference');
    expect(
      table.get('[data-recording-column="ATTENDANT"] > span:last-child').text()
    ).toBe('SYNTHETIC last attendant');
    API.recordings.mockResolvedValue(page());
    await wrapper.get('[data-recording-header] button').trigger('click');
    await flushPromises();
    expect(
      wrapper
        .get('[data-recording-column="ATTENDANT"] > span:last-child')
        .text()
    ).toBe('JRC_CONTACT_CENTER.RECORDINGS.CONTEXT.UNKNOWN');
    expect(wrapper.get('[data-recordings-table]').text()).not.toContain(
      'SYNTHETIC last attendant'
    );
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });

  it('shows a native human revision separately from original quality and removes it when the next authorized read hides history', async () => {
    nativeStore.user = ref({ id: 7, accounts: [] });
    nativeStore.route = {
      params: { accountId: '1' },
      query: { recordings_mode: 'quality' },
    };
    API.units.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    API.queues.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    const quality = {
      available: true,
      sentiment: 'positivo',
      quality_score: 0,
      observed_at: '2026-11-27T10:00:00Z',
      human_review: { revision: 3 },
    };
    const data = {
      ...page([{ ...row, quality }]).data,
      meta: { page: 1, per_page: 20, pages: 1, total: 1 },
      observed_at: '2026-11-27T11:00:00Z',
      quality_summary: {
        universe: 1,
        analyzed: 1,
        without_analysis: 0,
        unclassified: 0,
        counts: { positivo: 1, neutro: 0, negativo: 0 },
        percentages: { positivo: 100, neutro: 0, negativo: 0 },
        denominator: 'latest_original_analyses',
        quality_measured: 1,
        quality_average: 0,
      },
    };
    API.recordingQualityReport.mockResolvedValue({ data });
    const wrapper = mount(RecordingsPage, {
      global: { stubs: { Icon: true } },
    });
    wrappers.push(wrapper);
    await flushPromises();
    expect(wrapper.get('[data-recording-human-review="11"]').text()).toBe(
      'JRC_CONTACT_CENTER.QUALITY_REVIEW.REVISION 3'
    );
    expect(wrapper.get('[data-recording-quality="11"]').text()).toContain(
      'JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.POSITIVE'
    );
    expect(
      wrapper.get('[data-quality-filter="positivo"] > span:nth-child(2)').text()
    ).toBe('1');
    data.items[0].quality = { ...quality, human_review: null };
    await wrapper.get('[data-recording-header] button').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-recording-human-review]').exists()).toBe(false);
    expect(wrapper.get('[data-recording-quality="11"]').text()).toContain(
      'JRC_CONTACT_CENTER.RECORDINGS.QUALITY_REPORT.POSITIVE'
    );
    expect(API.recordingBytes).not.toHaveBeenCalled();
  });
});

describe('native authorized period summary', () => {
  const totals = {
    total: 41,
    duration_measured_count: 40,
    duration_missing_count: 1,
    duration_seconds: 0,
    duration_unit: 'seconds',
  };
  const response = () => ({ data: { ...page().data, summary: { ...totals } } });
  it('retains real zero duration and the whole filtered denominator on a page change', async () => {
    API.recordings.mockResolvedValue(response());
    const { state } = fixture();
    await flushPromises();
    expect(state.summary.value).toEqual(totals);
    state.changePage(2);
    await flushPromises();
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ page: 2 })
    );
    expect(state.summary.value).toEqual(totals);
    expect(state.items.value).toHaveLength(1);
  });
  it('keeps all-unknown duration null and removes totals immediately on reload or access refusal', async () => {
    API.recordings.mockResolvedValue({
      data: {
        ...page().data,
        summary: {
          ...totals,
          duration_measured_count: 0,
          duration_missing_count: 41,
          duration_seconds: null,
        },
      },
    });
    const { state } = fixture();
    await flushPromises();
    expect(state.summary.value.duration_seconds).toBeNull();
    API.recordings.mockRejectedValueOnce({ response: { status: 403 } });
    const pending = state.load();
    expect(state.summary.value).toBeNull();
    await pending;
    expect(state.summary.value).toBeNull();
    expect(state.items.value).toEqual([]);
    expect(state.error.value).toBe('DENIED');
  });
  it('discards old-profile totals when a delayed authorized response arrives after a profile change', async () => {
    let finish;
    API.recordings.mockReturnValueOnce(
      new Promise(resolve => {
        finish = resolve;
      })
    );
    const { state, actorScope } = fixture();
    await flushPromises();
    actorScope.value = 'SYNTHETIC-other-profile';
    await flushPromises();
    finish(response());
    await flushPromises();
    expect(state.summary.value).toBeNull();
    expect(state.items.value).toEqual([row]);
  });
  it.each([
    { total: 42 },
    { duration_missing_count: -1 },
    { duration_seconds: null },
  ])(
    'rejects inconsistent totals without displaying an invented measurement: %j',
    async invalid => {
      API.recordings.mockResolvedValue({
        data: { ...page().data, summary: { ...totals, ...invalid } },
      });
      const { state } = fixture();
      await flushPromises();
      expect(state.summary.value).toBeNull();
      expect(state.items.value).toEqual([]);
      expect(state.error.value).toBe('ERROR');
    }
  );
});

// Reuses the applied native list query. These are Vue boundary checks, not a
// replacement for native CSV authorization and actual Chrome downloads.
describe('applied native recording metadata export criteria', () => {
  it('freezes the server period and excludes pagination and unrelated module query values', async () => {
    const { state } = fixture({
      recordings_page: '2',
      recordings_q: 'SYNTHETIC applied',
      recordings_unit_id: '11',
      recordings_contact_id: '33',
      recordings_customer_company_id: '41',
    });
    await flushPromises();
    expect(state.appliedReportCriteria.value).toEqual({
      from: '2026-11-20',
      to: '2026-11-26',
      q: 'SYNTHETIC applied',
      contact_id: '33',
      customer_company_id: '41',
      attendant_id: '',
      team_id: '',
      ticket_protocol: '',
      unit_id: '11',
      queue_id: '',
      status: '',
      direction: '',
    });
    expect(state.appliedReportCriteria.value).not.toHaveProperty('page');
    expect(state.appliedReportCriteria.value).not.toHaveProperty('per_page');
    expect(state.appliedReportCriteria.value).not.toHaveProperty(
      'preserved_other_module'
    );
  });

  it('keeps unsaved filter edits out of an export until a successful applied search', async () => {
    const { state } = fixture({ recordings_q: 'SYNTHETIC initial' });
    await flushPromises();
    state.filters.value.q = 'SYNTHETIC reviewed';
    expect(state.appliedReportCriteria.value.q).toBe('SYNTHETIC initial');
    await state.apply();
    await flushPromises();
    expect(state.appliedReportCriteria.value.q).toBe('SYNTHETIC reviewed');
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ q: 'SYNTHETIC reviewed' })
    );
  });

  it('does not invent export dates from an incomplete native period', async () => {
    API.recordings.mockResolvedValue({
      data: { ...page().data, period: { timezone: 'UTC' } },
    });
    const { state } = fixture();
    await flushPromises();
    expect(state.items.value).toEqual([row]);
    expect(state.appliedReportCriteria.value).toBeNull();
  });

  it('withdraws the applied export query while reloading and after current access is denied', async () => {
    const { state } = fixture();
    await flushPromises();
    expect(state.appliedReportCriteria.value).not.toBeNull();
    API.recordings.mockRejectedValueOnce({ response: { status: 403 } });
    const pending = state.load();
    expect(state.appliedReportCriteria.value).toBeNull();
    await pending;
    expect(state.appliedReportCriteria.value).toBeNull();
    expect(state.items.value).toEqual([]);
    expect(state.error.value).toBe('DENIED');
  });

  it('does not restore old-profile export criteria from a delayed list response', async () => {
    let finish;
    API.recordings
      .mockReturnValueOnce(
        new Promise(resolve => {
          finish = resolve;
        })
      )
      .mockResolvedValueOnce({
        data: {
          ...page().data,
          period: { from: '2026-11-21', to: '2026-11-27', timezone: 'UTC' },
        },
      });
    const { state, actorScope } = fixture();
    await flushPromises();
    actorScope.value = 'SYNTHETIC current profile';
    expect(state.appliedReportCriteria.value).toBeNull();
    await flushPromises();
    expect(state.appliedReportCriteria.value.from).toBe('2026-11-21');
    finish(page());
    await flushPromises();
    expect(state.appliedReportCriteria.value.from).toBe('2026-11-21');
    expect(state.appliedReportCriteria.value.to).toBe('2026-11-27');
  });
});

describe('explicit native customer recording criteria', () => {
  it('withdraws customer, unit and queue names after a server access refusal even when the cached profile is unchanged', async () => {
    nativeStore.user = ref({ id: 7, accounts: [] });
    nativeStore.route = {
      params: { accountId: '1' },
      query: { recordings_contact_id: '33' },
    };
    API.units.mockResolvedValue({
      data: {
        items: [{ id: 21, name: 'SYNTHETIC private unit after refusal' }],
        meta: { pages: 1 },
      },
    });
    API.queues.mockResolvedValue({
      data: {
        items: [{ id: 31, name: 'SYNTHETIC private queue after refusal' }],
        meta: { pages: 1 },
      },
    });
    const wrapper = mount(RecordingsPage, {
      global: { stubs: { Icon: true } },
    });
    wrappers.push(wrapper);
    await flushPromises();
    expect(wrapper.find('[data-recording-customer-filter-stub]').exists()).toBe(
      true
    );
    expect(wrapper.text()).toContain('SYNTHETIC private unit after refusal');
    expect(wrapper.text()).toContain('SYNTHETIC private queue after refusal');
    API.recordings.mockRejectedValueOnce({ response: { status: 403 } });
    await wrapper.get('[data-recording-header] button').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-recording-customer-filter-stub]').exists()).toBe(
      false
    );
    expect(wrapper.findAll('[data-acw-rule-target]')).toHaveLength(0);
    expect(wrapper.text()).not.toContain(
      'SYNTHETIC private unit after refusal'
    );
    expect(wrapper.text()).not.toContain(
      'SYNTHETIC private queue after refusal'
    );
    expect(nativeStore.route.query.recordings_contact_id).toBe('33');
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ contact_id: '33' })
    );
  });

  it('preserves the selected customer when switching to quality and selecting a sentiment segment', async () => {
    API.recordingQualityReport.mockResolvedValue({
      data: {
        ...page().data,
        meta: { page: 1, per_page: 20, pages: 1, total: 1 },
        items: [
          {
            ...row,
            quality: { available: false, sentiment: null, quality_score: null },
          },
        ],
        observed_at: '2026-11-27T11:00:00Z',
        quality_summary: {
          universe: 1,
          analyzed: 0,
          without_analysis: 1,
          unclassified: 0,
          counts: { positivo: 0, neutro: 0, negativo: 0 },
          percentages: { positivo: null, neutro: null, negativo: null },
          denominator: 'latest_original_analyses',
          quality_measured: 0,
          quality_average: null,
        },
      },
    });
    const { state, routeQuery } = fixture({
      recordings_contact_id: '33',
      recordings_attendant_id: '17',
      recordings_team_id: '23',
      recordings_page: '2',
    });
    await flushPromises();
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ page: 2 })
    );
    await state.changeMode(true);
    await flushPromises();
    expect(state.error.value).toBe('');
    expect(API.recordingQualityReport).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        contact_id: '33',
        attendant_id: '17',
        team_id: '23',
        sentiment: '',
        page: 1,
      })
    );
    expect(state.page.value).toBe(1);
    expect(routeQuery.value.recordings_page).toBeUndefined();
    await state.filterSentiment('without_analysis');
    await flushPromises();
    expect(routeQuery.value.recordings_contact_id).toBe('33');
    expect(API.recordingQualityReport).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        contact_id: '33',
        sentiment: 'without_analysis',
      })
    );
    expect(state.qualitySummary.value.universe).toBe(1);
  });

  it('keeps an unapplied customer selection out of the export criteria', async () => {
    const { state } = fixture({ recordings_contact_id: '33' });
    await flushPromises();
    state.filters.value.contact_id = '44';
    expect(state.appliedReportCriteria.value.contact_id).toBe('33');
    await state.apply();
    await flushPromises();
    expect(state.appliedReportCriteria.value.contact_id).toBe('44');
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ contact_id: '44', page: 1 })
    );
  });

  it('withdraws current rows and export after customer access is refused without retrying an unfiltered list', async () => {
    const { state } = fixture({ recordings_contact_id: '33' });
    await flushPromises();
    API.recordings.mockRejectedValueOnce({ response: { status: 403 } });
    const count = API.recordings.mock.calls.length;
    await state.load();
    expect(state.error.value).toBe('DENIED');
    expect(state.items.value).toEqual([]);
    expect(state.appliedReportCriteria.value).toBeNull();
    expect(state.filters.value.contact_id).toBe('33');
    expect(API.recordings).toHaveBeenCalledTimes(count + 1);
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ contact_id: '33' })
    );
  });

  it.each([
    { key: 'recordings_contact_id', value: ['33', '44'] },
    { key: 'recordings_contact_id', value: { id: '33' } },
    { key: 'recordings_ticket_protocol', value: ['33', '44'] },
    { key: 'recordings_ticket_protocol', value: { id: '33' } },
  ])(
    'rejects ambiguous native URL criteria %j without requesting a broader scope',
    async ({ key, value }) => {
      const { state } = fixture({ [key]: value });
      await flushPromises();
      expect(API.recordings).not.toHaveBeenCalled();
      expect(API.recordingQualityReport).not.toHaveBeenCalled();
      expect(state.error.value).toBe('ERROR');
    }
  );
});

describe('approved native last-attendant and current queue-team recording criteria', () => {
  it('restores both typed IDs from the URL and keeps them in pagination and applied export criteria until explicit clearing', async () => {
    const { state, routeQuery } = fixture({
      recordings_attendant_id: '17',
      recordings_team_id: '23',
      recordings_ticket_protocol: '#39',
      recordings_customer_company_id: '41',
      recordings_page: '2',
    });
    await flushPromises();
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        attendant_id: '17',
        team_id: '23',
        ticket_protocol: '#39',
        customer_company_id: '41',
        page: 2,
      })
    );
    expect(state.appliedReportCriteria.value).toMatchObject({
      attendant_id: '17',
      team_id: '23',
      ticket_protocol: '#39',
      customer_company_id: '41',
    });
    await state.changePage(3);
    await flushPromises();
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        attendant_id: '17',
        team_id: '23',
        ticket_protocol: '#39',
        customer_company_id: '41',
        page: 3,
      })
    );
    await state.clearFilters();
    await flushPromises();
    expect(routeQuery.value.recordings_attendant_id).toBeUndefined();
    expect(routeQuery.value.recordings_team_id).toBeUndefined();
    expect(routeQuery.value.recordings_ticket_protocol).toBeUndefined();
    expect(routeQuery.value.recordings_customer_company_id).toBeUndefined();
    expect(routeQuery.value.preserved_other_module).toBe('yes');
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({
        attendant_id: '',
        team_id: '',
        ticket_protocol: '',
        page: 1,
      })
    );
  });

  it('shows current-team lookup only for its server-derived native authority and removes it after a real-source denial', async () => {
    nativeStore.user = ref({ id: 7, accounts: [] });
    nativeStore.route = { params: { accountId: '1' }, query: {} };
    API.units.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    API.queues.mockResolvedValue({ data: { items: [], meta: { pages: 1 } } });
    const wrapper = mount(RecordingsPage, {
      global: { stubs: { Icon: true } },
    });
    wrappers.push(wrapper);
    await flushPromises();
    expect(wrapper.find('[data-recording-attendant-filter]').exists()).toBe(
      true
    );
    expect(wrapper.find('[data-recording-team-filter]').exists()).toBe(false);
    expect(wrapper.find('[data-recording-ticket-filter]').exists()).toBe(false);
    expect(API.administrativeList).not.toHaveBeenCalled();
    const allowed = context();
    allowed.data.capabilities.recording_team_filter = true;
    allowed.data.capabilities.recording_ticket_filter = true;
    API.context.mockResolvedValue(allowed);
    await wrapper.get('[data-recording-header] button').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-recording-team-filter]').exists()).toBe(true);
    expect(wrapper.find('[data-recording-ticket-filter]').exists()).toBe(true);
    expect(API.administrativeList).toHaveBeenCalledWith('1', 'teams', {
      q: '',
      page: 1,
      per_page: 20,
    });
    API.recordings.mockRejectedValueOnce({ response: { status: 401 } });
    await wrapper.get('[data-recording-header] button').trigger('click');
    await flushPromises();
    expect(wrapper.find('[data-recording-team-filter]').exists()).toBe(false);
    expect(wrapper.find('[data-recording-ticket-filter]').exists()).toBe(false);
    expect(wrapper.find('[data-recording-attendant-filter]').exists()).toBe(
      false
    );
  });

  it('withdraws recording data on an attendant lookup denial without refetch loops or restoring a late list result', async () => {
    let finish;
    API.recordings.mockImplementationOnce(
      () =>
        new Promise(resolve => {
          finish = resolve;
        })
    );
    const { state } = fixture();
    await flushPromises();
    state.denyAccess();
    finish(page([{ ...row, unique_id: 'SYNTHETIC stale recording' }]));
    await flushPromises();
    expect(state.items.value).toEqual([]);
    expect(state.capabilities.value).toEqual({});
    expect(state.appliedReportCriteria.value).toBeNull();
    expect(state.error.value).toBe('DENIED');
    expect(state.loading.value).toBe(false);
    expect(API.recordings).toHaveBeenCalledTimes(1);
  });
});

describe('operational recording independence from optional NICO availability', () => {
  it('keeps an AI failure explicit and allows returning to the native authorized list with the same filters', async () => {
    API.recordingQualityReport.mockRejectedValueOnce({
      response: { status: 503 },
    });
    const { state, routeQuery } = fixture({
      recordings_mode: 'quality',
      recordings_unit_id: '9',
      recordings_attendant_id: '17',
    });
    await flushPromises();
    expect(state.error.value).toBe('QUALITY_UNAVAILABLE');
    expect(state.items.value).toEqual([]);
    expect(API.recordings).not.toHaveBeenCalled();

    await state.changeMode(false);
    await flushPromises();
    expect(state.error.value).toBe('');
    expect(state.items.value).toEqual([row]);
    expect(state.qualitySummary.value).toBeNull();
    expect(state.appliedReportCriteria.value).toMatchObject({
      unit_id: '9',
      attendant_id: '17',
    });
    expect(API.recordings).toHaveBeenLastCalledWith(
      '1',
      expect.objectContaining({ unit_id: '9', attendant_id: '17' })
    );
    expect(routeQuery.value.recordings_mode).toBeUndefined();
    expect(routeQuery.value.preserved_other_module).toBe('yes');
  });

  it('does not let a late NICO failure overwrite a newer operational result', async () => {
    let failQuality;
    API.recordingQualityReport.mockImplementationOnce(
      () =>
        new Promise((resolve, reject) => {
          failQuality = reject;
        })
    );
    const { state } = fixture({ recordings_mode: 'quality' });
    await flushPromises();
    await state.changeMode(false);
    await flushPromises();
    expect(state.items.value).toEqual([row]);
    failQuality({ response: { status: 503 } });
    await flushPromises();
    expect(state.error.value).toBe('');
    expect(state.items.value).toEqual([row]);
    expect(state.appliedReportCriteria.value).not.toBeNull();
    expect(API.recordingQualityReport).toHaveBeenCalledTimes(1);
    expect(API.recordings).toHaveBeenCalledTimes(1);
  });
});
