import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { defineComponent, ref } from 'vue';
import { enableAutoUnmount, mount } from '@vue/test-utils';
import { webcrypto, createHash } from 'node:crypto';
import { Blob as NativeBlob } from 'node:buffer';
import API from 'dashboard/api/jrcContactCenter';
import { useRecordingArchive } from './useRecordingArchive';

vi.mock('dashboard/api/jrcContactCenter', () => ({
  default: { recordingArchive: vi.fn() },
}));
const row = id => ({
  id,
  call_session_id: String(Number(id) + 100),
  recording_state: 'requestable',
});
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const receipt = (
  account,
  items,
  bytes = Buffer.from([80, 75, 3, 4, 1, 2, 3, 4])
) => ({
  status: 200,
  data: new NativeBlob([bytes], { type: 'application/zip' }),
  headers: {
    'x-jrc-recording-archive-account': account,
    'x-jrc-recording-archive-selection': sha(JSON.stringify(items)),
    'x-jrc-recording-archive-count': String(items.length),
    'x-jrc-recording-archive-bytes': String(bytes.length),
    'x-jrc-recording-archive-sha256': sha(bytes),
  },
});
const fixture = () => {
  const accountId = ref('1');
  const actorScope = ref('SYNTHETIC current profile');
  const rows = ref([row('11'), row('12')]);
  const allowed = ref(true);
  const limits = ref({ max_entries: 20, max_bytes: 40 * 1024 ** 2 });
  const loading = ref(false);
  const onDenied = vi.fn();
  let state;
  const wrapper = mount(
    defineComponent({
      setup() {
        state = useRecordingArchive({
          accountId,
          actorScope,
          rows,
          allowed,
          limits,
          loading,
          onDenied,
        });
        return () => null;
      },
    })
  );
  state.dialog.value = { open: vi.fn(), close: vi.fn() };
  const select = () => state.toggle(rows.value[0]);
  const review = () => {
    select();
    state.open();
    state.reviewed.value = true;
  };
  return {
    state,
    wrapper,
    accountId,
    actorScope,
    rows,
    allowed,
    limits,
    loading,
    onDenied,
    select,
    review,
  };
};
enableAutoUnmount(afterEach);
beforeEach(() => {
  vi.stubGlobal('crypto', webcrypto);
  vi.stubGlobal('Blob', NativeBlob);
  URL.createObjectURL = vi.fn(() => 'blob:synthetic-private-archive');
  URL.revokeObjectURL = vi.fn();
  vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {});
  API.recordingArchive.mockImplementation(async (account, items) =>
    receipt(account, items)
  );
});
afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
  vi.clearAllMocks();
});

describe('page-local private recording download and current authority', () => {
  it('requires explicit review and does not request media on selection or opening', async () => {
    const f = fixture();
    f.select();
    f.state.open();
    await f.state.download();
    expect(f.state.dialog.value.open).toHaveBeenCalledOnce();
    expect(API.recordingArchive).not.toHaveBeenCalled();
    expect(f.state.canDownload.value).toBe(false);
  });
  it('checks the current selection, checksum, account and private response before one browser delivery', async () => {
    const f = fixture();
    f.review();
    await f.state.download();
    expect(API.recordingArchive).toHaveBeenCalledWith(
      '1',
      [{ call_session_id: '111', recording_id: '11' }],
      { signal: expect.any(AbortSignal) }
    );
    expect(HTMLAnchorElement.prototype.click).toHaveBeenCalledOnce();
    expect(f.state.delivered.value).toBe(true);
    expect(f.state.canDownload.value).toBe(false);
    await f.state.download();
    expect(API.recordingArchive).toHaveBeenCalledOnce();
  });
  it('does not infer download authority from available rows', async () => {
    const f = fixture();
    f.allowed.value = false;
    f.review();
    await f.state.download();
    expect(f.state.ids.value).toEqual([]);
    expect(API.recordingArchive).not.toHaveBeenCalled();
  });
  it('does not select recordings whose private source is unavailable or whose IDs are malformed', () => {
    const f = fixture();
    [
      { ...row('11'), recording_state: 'pending' },
      row('../1'),
      { ...row('11'), call_session_id: null },
    ].forEach(item => {
      expect(f.state.selectable(item)).toBe(false);
      f.state.toggle(item);
    });
    expect(f.state.ids.value).toEqual([]);
  });
  it('enforces the server-advertised entry limit while still allowing deselection', () => {
    const f = fixture();
    f.limits.value = { max_entries: 1, max_bytes: 100 };
    f.select();
    expect(f.state.selectable(f.rows.value[1])).toBe(false);
    f.state.toggle(f.rows.value[1]);
    expect(f.state.ids.value).toEqual(['11']);
    f.state.toggle(f.rows.value[0]);
    expect(f.state.ids.value).toEqual([]);
  });
  it('withholds selection for absent or unsafe technical limits', () => {
    const f = fixture();
    [
      null,
      { max_entries: 21, max_bytes: 10 },
      { max_entries: 20, max_bytes: 50 * 1024 ** 2 },
    ].forEach(value => {
      f.limits.value = value;
      f.select();
      expect(f.state.ids.value).toEqual([]);
    });
  });
  it('clears selection on account, profile, cohort, permission and limit changes', () => {
    const f = fixture();
    [
      () => {
        f.accountId.value = '2';
      },
      () => {
        f.actorScope.value = 'new';
      },
      () => {
        f.rows.value = [...f.rows.value];
      },
      () => {
        f.allowed.value = false;
      },
      () => {
        f.limits.value = null;
      },
    ].forEach(change => {
      f.allowed.value = true;
      f.limits.value = { max_entries: 20, max_bytes: 100 };
      f.select();
      change();
      expect(f.state.ids.value).toEqual([]);
      expect(f.state.reviewed.value).toBe(false);
    });
  });
  it('blocks simultaneous submissions before awaiting checksum or HTTP', async () => {
    const f = fixture();
    f.review();
    await Promise.all([f.state.download(), f.state.download()]);
    expect(API.recordingArchive).toHaveBeenCalledOnce();
  });
  it('does not deliver a late response from the previously selected account', async () => {
    const f = fixture();
    let resolve;
    API.recordingArchive.mockImplementation(
      (account, items) =>
        new Promise(yes => {
          resolve = () => yes(receipt(account, items));
        })
    );
    f.review();
    const pending = f.state.download();
    await vi.waitFor(() => expect(resolve).toBeTypeOf('function'));
    f.accountId.value = '2';
    resolve();
    await pending;
    expect(URL.createObjectURL).not.toHaveBeenCalled();
    expect(f.state.ids.value).toEqual([]);
  });
  it('aborts its own pending request and withholds bytes after the dialog closes', async () => {
    const f = fixture();
    let resolve;
    API.recordingArchive.mockImplementation(
      (account, items) =>
        new Promise(yes => {
          resolve = () => yes(receipt(account, items));
        })
    );
    f.review();
    const pending = f.state.download();
    await vi.waitFor(() => expect(resolve).toBeTypeOf('function'));
    const options = API.recordingArchive.mock.calls[0][2];
    f.state.close();
    expect(options.signal.aborted).toBe(true);
    resolve();
    await pending;
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });
  it('withdraws the current cohort after access is denied rather than keeping private rows', async () => {
    const f = fixture();
    f.review();
    API.recordingArchive.mockRejectedValue({ response: { status: 403 } });
    await f.state.download();
    expect(f.onDenied).toHaveBeenCalledOnce();
    expect(f.state.ids.value).toEqual([]);
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });
  it('preserves selection on an integration failure without automatically retrying', async () => {
    const f = fixture();
    f.review();
    API.recordingArchive.mockRejectedValue({ response: { status: 503 } });
    await f.state.download();
    expect(f.state.error.value).toBe('FAILED');
    expect(f.state.ids.value).toEqual(['11']);
    expect(API.recordingArchive).toHaveBeenCalledOnce();
    expect(f.state.canDownload.value).toBe(true);
  });
  it('blocks a source conflict until the list and selection are reviewed again', async () => {
    const f = fixture();
    f.review();
    API.recordingArchive.mockRejectedValue({ response: { status: 409 } });
    await f.state.download();
    expect(f.state.error.value).toBe('CHANGED');
    expect(f.state.canDownload.value).toBe(false);
    await f.state.download();
    expect(API.recordingArchive).toHaveBeenCalledOnce();
  });
  it('retains a rejected oversized selection for manual correction', async () => {
    const f = fixture();
    f.review();
    API.recordingArchive.mockRejectedValue({ response: { status: 422 } });
    await f.state.download();
    expect(f.state.error.value).toBe('LIMIT_OR_INPUT');
    expect(f.state.ids.value).toEqual(['11']);
  });
  it.each([
    ['account', '2'],
    ['selection', 'a'.repeat(64)],
    ['count', '2'],
    ['bytes', '999'],
    ['sha256', 'b'.repeat(64)],
  ])(
    'rejects a mismatched response %s before creating an object URL',
    async (key, value) => {
      const f = fixture();
      f.review();
      API.recordingArchive.mockImplementation(async (account, items) => {
        const response = receipt(account, items);
        response.headers[`x-jrc-recording-archive-${key}`] = value;
        return response;
      });
      await f.state.download();
      expect(f.state.error.value).toBe('INVALID_RESPONSE');
      expect(URL.createObjectURL).not.toHaveBeenCalled();
    }
  );

  it('refuses a non-ZIP signature even when the server checksum matches its bytes', async () => {
    const f = fixture();
    f.review();
    API.recordingArchive.mockImplementation(async (account, items) =>
      receipt(account, items, Buffer.from('SYNTHETIC unsafe'))
    );
    await f.state.download();
    expect(f.state.error.value).toBe('INVALID_RESPONSE');
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });
  it('does not release a mislabeled binary or an aggregate exceeding the advertised byte limit', async () => {
    const f = fixture();
    f.limits.value = { max_entries: 20, max_bytes: 1 };
    f.review();
    API.recordingArchive.mockImplementation(async (account, items) =>
      receipt(account, items, Buffer.alloc(70_000))
    );
    await f.state.download();
    expect(f.state.error.value).toBe('INVALID_RESPONSE');
    API.recordingArchive.mockImplementation(async (account, items) => ({
      ...receipt(account, items),
      data: new NativeBlob(['fake'], { type: 'application/octet-stream' }),
    }));
    await f.state.download();
    expect(URL.createObjectURL).not.toHaveBeenCalled();
  });
  it('revokes the delivered private object URL when the cohort changes', async () => {
    const f = fixture();
    f.review();
    await f.state.download();
    f.rows.value = [];
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(
      'blob:synthetic-private-archive'
    );
    expect(f.state.delivered.value).toBe(false);
    expect(f.state.ids.value).toEqual([]);
  });
  it('revokes private object URLs on unmount without changing original recordings', async () => {
    const f = fixture();
    const original = JSON.stringify(f.rows.value);
    f.review();
    await f.state.download();
    f.wrapper.unmount();
    expect(URL.revokeObjectURL).toHaveBeenCalledWith(
      'blob:synthetic-private-archive'
    );
    expect(JSON.stringify(f.rows.value)).toBe(original);
  });
});
