import { computed, onBeforeUnmount, ref, watch } from 'vue';
import API from 'dashboard/api/jrcContactCenter';
import { nativeRecordingId } from '../helpers/recordingInternalShareApi';

const digest = async bytes => {
  const value = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(value), byte =>
    byte.toString(16).padStart(2, '0')
  ).join('');
};
const descriptor = row => ({
  call_session_id: String(row.call_session_id),
  recording_id: String(row.id),
});
const validRow = row => {
  try {
    nativeRecordingId(row.id);
    nativeRecordingId(row.call_session_id);
    return row.recording_state === 'requestable';
  } catch {
    return false;
  }
};
const validLimits = value =>
  Number.isSafeInteger(value?.max_entries) &&
  value.max_entries > 0 &&
  value.max_entries <= 20 &&
  Number.isSafeInteger(value.max_bytes) &&
  value.max_bytes > 0 &&
  value.max_bytes <= 40 * 1024 ** 2;

// Selection is page-local. Every byte is independently reauthorized by the
// existing native recording scopes; IDs, checkboxes and digests grant no access.
export const useRecordingArchive = ({
  accountId,
  actorScope,
  rows,
  allowed,
  limits,
  loading,
  onDenied,
}) => {
  const dialog = ref(null);
  const ids = ref([]);
  const reviewed = ref(false);
  const busy = ref(false);
  const delivered = ref(false);
  const changed = ref(false);
  const error = ref('');
  let generation = 0;
  let controller;
  let objectUrl = '';
  const revoke = () => {
    if (objectUrl) URL.revokeObjectURL(objectUrl);
    objectUrl = '';
  };
  const close = () => {
    generation += 1;
    controller?.abort();
    revoke();
    busy.value = false;
    reviewed.value = false;
    delivered.value = false;
    error.value = '';
  };
  const reset = () => {
    close();
    ids.value = [];
    changed.value = false;
    dialog.value?.close();
  };
  const selected = row => ids.value.includes(String(row.id));
  const selectedRows = computed(() => rows.value.filter(selected));
  const selectable = row =>
    allowed.value &&
    validLimits(limits.value) &&
    !busy.value &&
    !loading.value &&
    validRow(row) &&
    (selected(row) || ids.value.length < limits.value.max_entries);
  const toggle = row => {
    if (!selectable(row)) return;
    close();
    changed.value = false;
    const id = String(row.id);
    ids.value = selected(row)
      ? ids.value.filter(value => value !== id)
      : [...ids.value, id];
  };
  const admitted = computed(
    () =>
      allowed.value &&
      validLimits(limits.value) &&
      selectedRows.value.length > 0 &&
      selectedRows.value.length === ids.value.length &&
      selectedRows.value.every(validRow) &&
      ids.value.length <= limits.value.max_entries &&
      !loading.value &&
      !changed.value
  );
  const canDownload = computed(
    () => admitted.value && reviewed.value && !busy.value && !delivered.value
  );
  const open = () => {
    if (!admitted.value || busy.value) return;
    close();
    dialog.value.open();
  };
  const download = async () => {
    if (!canDownload.value) return;
    busy.value = true;
    error.value = '';
    generation += 1;
    const own = generation;
    const account = String(accountId.value);
    const items = selectedRows.value.map(descriptor);
    controller = new AbortController();
    try {
      const selection = await digest(
        new TextEncoder().encode(JSON.stringify(items))
      );
      if (own !== generation) return;
      const response = await API.recordingArchive(account, items, {
        signal: controller.signal,
      });
      if (own !== generation) return;
      const { data, headers } = response;
      const maximum = limits.value.max_bytes + items.length * 2048 + 65536;
      const valid =
        response.status === 200 &&
        data instanceof Blob &&
        data.type === 'application/zip' &&
        data.size > 0 &&
        data.size <= maximum &&
        headers['x-jrc-recording-archive-account'] === account &&
        headers['x-jrc-recording-archive-selection'] === selection &&
        headers['x-jrc-recording-archive-count'] === String(items.length) &&
        headers['x-jrc-recording-archive-bytes'] === String(data.size) &&
        /^[a-f0-9]{64}$/.test(headers['x-jrc-recording-archive-sha256'] || '');
      if (!valid) throw new Error('INVALID_RESPONSE');
      const bytes = await data.arrayBuffer();
      const signature = Array.from(
        new Uint8Array(bytes, 0, Math.min(4, bytes.byteLength))
      );
      const checksum = await digest(bytes);
      if (own !== generation) return;
      if (
        signature.join(',') !== '80,75,3,4' ||
        checksum !== headers['x-jrc-recording-archive-sha256']
      )
        throw new Error('INVALID_RESPONSE');
      revoke();
      objectUrl = URL.createObjectURL(data);
      const anchor = document.createElement('a');
      anchor.href = objectUrl;
      anchor.download = 'gravacoes-selecionadas.zip';
      anchor.click();
      delivered.value = true;
    } catch (failure) {
      if (own !== generation) return;
      const status = failure.response?.status;
      if ([401, 403, 404].includes(status)) {
        reset();
        onDenied();
        return;
      }
      changed.value = status === 409;
      if (changed.value) error.value = 'CHANGED';
      else if (failure.message === 'INVALID_RESPONSE')
        error.value = 'INVALID_RESPONSE';
      else if (status === 422) error.value = 'LIMIT_OR_INPUT';
      else error.value = 'FAILED';
    } finally {
      if (own === generation) busy.value = false;
    }
  };
  watch([accountId, actorScope, rows, allowed, limits], reset, {
    flush: 'sync',
  });
  onBeforeUnmount(reset);
  return {
    dialog,
    ids,
    selectedRows,
    reviewed,
    busy,
    delivered,
    changed,
    error,
    admitted,
    canDownload,
    selected,
    selectable,
    toggle,
    open,
    close,
    reset,
    download,
  };
};
