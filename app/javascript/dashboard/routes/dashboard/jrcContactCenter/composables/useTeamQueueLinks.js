import { computed, onBeforeUnmount, ref, watch } from 'vue';
import API from 'dashboard/api/jrcContactCenterTeamQueues';

export const useTeamQueueLinks = ({
  accountId,
  teamId,
  authority,
  onDenied,
  onSaved,
}) => {
  const current = ref(null);
  const selected = ref([]);
  const known = ref({});
  const candidates = ref([]);
  const query = ref('');
  const meta = ref({ page: 1, pages: 0, total: 0 });
  const loading = ref(false);
  const listing = ref(false);
  const saving = ref(false);
  const error = ref('');
  const listError = ref(false);
  const mustReload = ref(false);
  const saved = ref(false);
  const reviewedSelection = ref(null);
  let generation = 0;
  let listGeneration = 0;
  const fingerprint = () => JSON.stringify([...selected.value].sort());
  const reviewed = computed(() => reviewedSelection.value === fingerprint());
  const canSave = computed(
    () =>
      Boolean(current.value?.revision) &&
      reviewed.value &&
      !mustReload.value &&
      !loading.value &&
      !listing.value &&
      !saving.value &&
      selected.value.length <= 128 &&
      selected.value.every(id => known.value[id]?.eligible === true)
  );
  const remember = rows => {
    rows.forEach(row => {
      if (
        selected.value.includes(row.id) &&
        JSON.stringify(known.value[row.id]) !== JSON.stringify(row)
      )
        reviewedSelection.value = null;
      known.value[row.id] = row;
    });
  };
  const clear = () => {
    generation += 1;
    listGeneration += 1;
    current.value = null;
    selected.value = [];
    known.value = {};
    candidates.value = [];
    query.value = '';
    meta.value = { page: 1, pages: 0, total: 0 };
    loading.value = false;
    listing.value = false;
    saving.value = false;
    error.value = '';
    listError.value = false;
    mustReload.value = false;
    reviewedSelection.value = null;
    saved.value = false;
  };
  const denied = response => {
    if (![401, 403, 404].includes(response?.response?.status)) return false;
    clear();
    onDenied();
    return true;
  };
  const loadCandidates = async (page = 1) => {
    if (saving.value) return;
    const version = generation;
    listGeneration += 1;
    const request = listGeneration;
    listing.value = true;
    listError.value = false;
    try {
      const response = await API.candidates(accountId.value, teamId.value, {
        q: query.value,
        page,
      });
      if (version !== generation || request !== listGeneration) return;
      candidates.value = response.data.items;
      meta.value = response.data.meta;
      remember(candidates.value);
    } catch (failure) {
      if (version !== generation || request !== listGeneration) return;
      if (!denied(failure)) {
        candidates.value = [];
        listError.value = true;
      }
    } finally {
      if (version === generation && request === listGeneration)
        listing.value = false;
    }
  };
  const load = async ({ preserveDraft = false } = {}) => {
    if (saving.value) return;
    generation += 1;
    const version = generation;
    const draft = preserveDraft ? [...selected.value] : null;
    known.value = Object.fromEntries(
      (draft || []).map(id => [
        id,
        {
          id,
          name: known.value[id]?.name || id,
          eligible: false,
          reason: 'unverified',
        },
      ])
    );
    candidates.value = [];
    loading.value = true;
    error.value = '';
    reviewedSelection.value = null;
    try {
      const response = await API.show(accountId.value, teamId.value);
      if (version !== generation) return;
      current.value = response.data.item;
      remember(current.value.queues);
      selected.value = draft || current.value.queues.map(queue => queue.id);
      mustReload.value = false;
      await loadCandidates(meta.value.page);
    } catch (failure) {
      if (version !== generation) return;
      if (!denied(failure)) {
        error.value = 'LOAD_ERROR';
        mustReload.value = true;
      }
    } finally {
      if (version === generation) loading.value = false;
    }
  };
  const review = value => {
    reviewedSelection.value = value ? fingerprint() : null;
  };
  const useCurrent = () => {
    if (saving.value || !current.value) return;
    selected.value = current.value.queues.map(queue => queue.id);
    reviewedSelection.value = null;
  };
  const save = async () => {
    if (!canSave.value) return;
    const version = generation;
    const ids = [...selected.value];
    saving.value = true;
    saved.value = false;
    error.value = '';
    try {
      const response = await API.update(
        accountId.value,
        teamId.value,
        ids,
        current.value.revision
      );
      if (version !== generation) return;
      current.value = response.data.item;
      remember(current.value.queues);
      selected.value = current.value.queues.map(queue => queue.id);
      reviewedSelection.value = null;
      saved.value = true;
      onSaved();
    } catch (failure) {
      if (version !== generation || denied(failure)) return;
      const status = failure.response?.status;
      mustReload.value =
        [408, 409, 428].includes(status) || status >= 500 || !status;
      const code = failure.response?.data?.error;
      error.value = 'SAVE_ERROR';
      if (mustReload.value)
        error.value = [409, 428].includes(status) ? 'CONFLICT' : 'UNCERTAIN';
      if (code === 'ineligible_team_queue') {
        mustReload.value = true;
        error.value = 'INELIGIBLE';
      }
    } finally {
      if (version === generation) saving.value = false;
    }
  };
  watch([accountId, teamId, authority], clear, { flush: 'sync' });
  watch(
    selected,
    () => {
      saved.value = false;
    },
    { deep: true, flush: 'sync' }
  );
  onBeforeUnmount(clear);

  return {
    current,
    selected,
    known,
    candidates,
    query,
    meta,
    loading,
    listing,
    saving,
    error,
    listError,
    mustReload,
    saved,
    reviewed,
    canSave,
    clear,
    load,
    loadCandidates,
    review,
    useCurrent,
    save,
  };
};
