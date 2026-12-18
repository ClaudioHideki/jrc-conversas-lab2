import {
  computed,
  onBeforeUnmount,
  reactive,
  ref,
  shallowRef,
  watch,
} from 'vue';
import API from 'dashboard/api/jrcContactCenter';

export const useAudioQueueBindings = ({
  accountId,
  unitId,
  assetId,
  contextKey,
  canManage,
  onDenied,
}) => {
  const links = ref([]);
  const queues = ref([]);
  const versions = ref([]);
  const pages = reactive({
    links: { page: 1, pages: 0, total: 0 },
    queues: { page: 1, pages: 0, total: 0 },
    versions: { page: 1, pages: 0, total: 0 },
  });
  const loading = reactive({
    links: false,
    queues: false,
    versions: false,
    target: false,
  });
  const queueSearch = ref('');
  const queueId = ref('');
  const versionId = ref('');
  const target = shallowRef(null);
  const saving = ref(false);
  const error = ref('');
  const saved = ref(false);
  const blocked = ref(false);
  const intent = shallowRef(null);
  const reviewedIdentity = ref('');
  let session = 0;
  const serial = { links: 0, queues: 0, versions: 0, target: 0 };
  const scope = computed(() =>
    JSON.stringify([
      String(accountId.value),
      String(unitId.value),
      String(assetId.value),
      contextKey.value,
      canManage.value,
    ])
  );
  const openedScope = ref('');
  const current = (generation, origin) =>
    generation === session &&
    origin === scope.value &&
    canManage.value &&
    !blocked.value;
  const busy = computed(
    () => saving.value || Object.values(loading).some(Boolean)
  );
  const selectedVersion = computed(() =>
    versions.value.find(row => row.id === versionId.value)
  );
  const fingerprint = computed(() =>
    JSON.stringify([
      scope.value,
      queueId.value,
      target.value?.queue_revision,
      versionId.value,
    ])
  );
  const reviewed = computed(() => reviewedIdentity.value === fingerprint.value);
  const eligible = computed(
    () =>
      canManage.value &&
      !blocked.value &&
      openedScope.value === scope.value &&
      target.value?.queue_id === queueId.value &&
      !busy.value
  );
  const canLink = computed(() =>
    Boolean(
      eligible.value &&
        reviewed.value &&
        selectedVersion.value?.technical_verification?.ready === true
    )
  );
  const canUnlink = computed(() =>
    Boolean(
      eligible.value &&
        reviewed.value &&
        target.value?.binding?.status === 'linked' &&
        target.value.binding.audio_reference.asset_id === String(assetId.value)
    )
  );
  const canRetry = computed(() => Boolean(eligible.value && intent.value));
  const forget = () => {
    session += 1;
    links.value = [];
    queues.value = [];
    versions.value = [];
    queueId.value = '';
    versionId.value = '';
    target.value = null;
    saving.value = false;
    intent.value = null;
    reviewedIdentity.value = '';
    error.value = '';
    saved.value = false;
    Object.keys(loading).forEach(key => {
      loading[key] = false;
      if (pages[key])
        Object.assign(pages[key], { page: 1, pages: 0, total: 0 });
    });
  };
  const denied = () => {
    forget();
    blocked.value = true;
    onDenied();
  };
  const assertAccount = data => {
    if (String(data?.account_id) !== String(accountId.value))
      throw new Error('Invalid local queue audio account');
  };
  const pageMeta = (slot, meta) => {
    if (
      !Number.isSafeInteger(meta?.page) ||
      meta.page < 1 ||
      !Number.isSafeInteger(meta?.pages) ||
      meta.pages < 0 ||
      !Number.isSafeInteger(meta?.total) ||
      meta.total < 0
    )
      throw new Error('Invalid local queue audio page');
    Object.assign(pages[slot], meta);
  };
  const query = async (slot, request, apply) => {
    if (!canManage.value || blocked.value) return;
    const generation = session;
    const origin = scope.value;
    serial[slot] += 1;
    const sequence = serial[slot];
    loading[slot] = true;
    if (!intent.value) error.value = '';
    try {
      const response = await request();
      if (!current(generation, origin) || sequence !== serial[slot]) return;
      assertAccount(response.data);
      apply(response.data);
    } catch (failure) {
      if (!current(generation, origin) || sequence !== serial[slot]) return;
      if ([401, 403, 404].includes(failure?.response?.status)) denied();
      else if (!intent.value) error.value = 'LOAD_ERROR';
    } finally {
      if (current(generation, origin) && sequence === serial[slot])
        loading[slot] = false;
    }
  };
  const loadLinks = (page = 1) => {
    links.value = [];
    return query(
      'links',
      () =>
        API.audioQueueUsages(accountId.value, assetId.value, {
          page,
          per_page: 10,
        }),
      data => {
        if (
          data.audio_asset_id !== String(assetId.value) ||
          data.unit_id !== String(unitId.value) ||
          data.coverage !== 'current_local_queue_bindings_only' ||
          data.provider_configuration_verified !== false ||
          !Array.isArray(data.items) ||
          data.items.some(row => row.unit_id !== String(unitId.value))
        )
          throw new Error('Invalid local queue audio usage context');
        pageMeta('links', data.meta);
        links.value = data.items;
      }
    );
  };
  const loadQueues = (page = 1) => {
    if (intent.value || saving.value) return Promise.resolve();
    queues.value = [];
    queueId.value = '';
    target.value = null;
    reviewedIdentity.value = '';
    return query(
      'queues',
      () =>
        API.queues(accountId.value, {
          unit_id: unitId.value,
          q: queueSearch.value,
          page,
          per_page: 20,
        }),
      data => {
        if (
          !Array.isArray(data.items) ||
          data.items.some(row => String(row.unit_id) !== String(unitId.value))
        )
          throw new Error('Invalid native queue unit');
        pageMeta('queues', data.meta);
        queues.value = data.items;
      }
    );
  };
  const loadVersions = (page = 1) => {
    if (intent.value || saving.value) return Promise.resolve();
    versions.value = [];
    versionId.value = '';
    reviewedIdentity.value = '';
    return query(
      'versions',
      () =>
        API.audioVersions(accountId.value, assetId.value, {
          page,
          per_page: 20,
        }),
      data => {
        if (
          !Array.isArray(data.items) ||
          data.items.some(
            row =>
              row.unit_id !== String(unitId.value) ||
              row.audio_asset_id !== String(assetId.value) ||
              !/^[a-f0-9]{64}$/.test(row.sha256 || '')
          )
        )
          throw new Error('Invalid native audio version');
        pageMeta('versions', data.meta);
        versions.value = data.items;
      }
    );
  };
  const chooseQueue = id => {
    if (intent.value || saving.value) return Promise.resolve();
    queueId.value = String(id);
    target.value = null;
    reviewedIdentity.value = '';
    saved.value = false;
    if (!queueId.value) return Promise.resolve();
    const selected = queueId.value;
    return query(
      'target',
      () => API.queueAudioBinding(accountId.value, selected, unitId.value),
      data => {
        const item = data.item;
        if (selected !== queueId.value) return;
        if (
          item?.queue_id !== selected ||
          item.unit_id !== String(unitId.value) ||
          !/^[a-f0-9]{64}$/.test(item.queue_revision || '') ||
          item.local_only !== true ||
          item.provider_applied !== false
        )
          throw new Error('Invalid current queue audio revision');
        target.value = item;
      }
    );
  };
  const review = value => {
    reviewedIdentity.value = value === true ? fingerprint.value : '';
  };
  const submit = async status => {
    if (
      intent.value
        ? !canRetry.value
        : !(status === 'linked' ? canLink.value : canUnlink.value)
    )
      return;
    if (!intent.value)
      intent.value = Object.freeze({
        unit_id: String(unitId.value),
        queue_id: queueId.value,
        queue_revision: target.value.queue_revision,
        idempotency_key: crypto.randomUUID(),
        reviewed: true,
        status,
        audio_reference:
          status === 'linked'
            ? Object.freeze({
                asset_id: String(assetId.value),
                version_id: selectedVersion.value.id,
                sha256: selectedVersion.value.sha256,
              })
            : null,
      });
    const generation = session;
    const origin = scope.value;
    const submitted = intent.value;
    saving.value = true;
    error.value = '';
    saved.value = false;
    try {
      const response = await API.saveQueueAudioBinding(
        accountId.value,
        submitted.queue_id,
        unitId.value,
        submitted
      );
      if (!current(generation, origin)) return;
      assertAccount(response.data);
      const item = response.data.item;
      const binding = item?.binding;
      if (
        item?.queue_id !== submitted.queue_id ||
        item.unit_id !== submitted.unit_id ||
        !/^[a-f0-9]{64}$/.test(item.queue_revision || '') ||
        binding?.id !== submitted.idempotency_key ||
        binding.status !== submitted.status ||
        item.local_only !== true ||
        item.provider_applied !== false ||
        (submitted.status === 'linked' &&
          Object.entries(submitted.audio_reference).some(
            ([key, value]) => binding.audio_reference?.[key] !== value
          ))
      )
        throw new Error('Invalid native queue audio persistence receipt');
      target.value = item;
      intent.value = null;
      reviewedIdentity.value = '';
      saved.value = true;
      await loadLinks(1);
    } catch (failure) {
      if (!current(generation, origin)) return;
      if ([401, 403, 404].includes(failure?.response?.status)) denied();
      else if ([409, 422, 428].includes(failure?.response?.status)) {
        intent.value = null;
        reviewedIdentity.value = '';
        error.value = 'CONFLICT';
      } else error.value = 'UNKNOWN_RESULT';
    } finally {
      if (current(generation, origin)) saving.value = false;
    }
  };
  const reloadTarget = async () => {
    if (saving.value) return;
    intent.value = null;
    reviewedIdentity.value = '';
    const selected = queueId.value;
    await loadLinks(1);
    await loadVersions(1);
    if (selected) await chooseQueue(selected);
    else await loadQueues(1);
  };
  watch(
    scope,
    () => {
      forget();
      blocked.value = false;
      openedScope.value = scope.value;
      if (canManage.value) {
        loadLinks(1);
        loadQueues(1);
        loadVersions(1);
      }
    },
    { immediate: true }
  );
  onBeforeUnmount(forget);
  return {
    links,
    queues,
    versions,
    selectedVersion,
    pages,
    loading,
    queueSearch,
    queueId,
    versionId,
    target,
    saving,
    busy,
    error,
    saved,
    intent,
    reviewed,
    canLink,
    canUnlink,
    canRetry,
    loadLinks,
    loadQueues,
    loadVersions,
    chooseQueue,
    review,
    submit,
    reloadTarget,
  };
};
