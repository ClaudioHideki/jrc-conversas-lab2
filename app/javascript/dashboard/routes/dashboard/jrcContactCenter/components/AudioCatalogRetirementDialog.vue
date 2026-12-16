<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import API from 'dashboard/api/jrcContactCenter';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  unitId: { type: String, required: true },
  contextKey: { type: String, required: true },
  asset: { type: Object, default: null },
  selection: { type: Array, default: null },
  canManage: { type: Boolean, required: true },
});
const emit = defineEmits(['saved', 'close', 'denied']);
const { t } = useI18n();
const dialog = ref(null);
const entries = ref([]);
const opening = ref(false);
const saving = ref(false);
const reviewed = ref(false);
const error = ref('');
let generation = 0;
let submission = null;
const ids = computed(() => {
  const values =
    props.selection === null
      ? [props.asset?.id]
      : props.selection.map(item => item?.assetId);
  return values.length > 0 &&
    values.length <= 20 &&
    values.every(
      id => typeof id === 'string' && /^[1-9][0-9]{0,18}$/.test(id)
    ) &&
    new Set(values).size === values.length
    ? values
    : [];
});
const messages = computed(() => ({
  ERROR: t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.ERROR'),
  CONFLICT: t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.CONFLICT'),
  RECEIPT: t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.RECEIPT'),
  ALREADY_RETIRED: t(
    'JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.ALREADY_RETIRED'
  ),
}));
const sameItem = (data, id) =>
  String(data?.account_id) === String(props.accountId) &&
  data?.item?.id === id &&
  data.item.unit_id === props.unitId &&
  typeof data.item.revision === 'string' &&
  /^[a-f0-9]{64}$/.test(data.item.revision);
const validUsages = (data, id, coverage) =>
  String(data?.account_id) === String(props.accountId) &&
  data.audio_asset_id === id &&
  data.unit_id === props.unitId &&
  data.coverage === coverage &&
  data.provider_configuration_verified === false &&
  Array.isArray(data.items) &&
  data.items.length <= 5 &&
  Number.isSafeInteger(data.meta?.total) &&
  data.meta.total >= data.items.length;
const canSave = computed(
  () =>
    props.canManage &&
    entries.value.length > 0 &&
    entries.value.length === ids.value.length &&
    entries.value.every(row => row.asset.catalog_state === 'active') &&
    reviewed.value &&
    !opening.value &&
    !saving.value &&
    !error.value
);
const clear = () => {
  generation += 1;
  entries.value = [];
  reviewed.value = false;
  submission = null;
  opening.value = false;
  saving.value = false;
};
const close = () => {
  clear();
  emit('close');
};
const denied = () => {
  clear();
  emit('denied');
  emit('close');
};
const open = async () => {
  if (
    !props.canManage ||
    !ids.value.length ||
    (props.asset && props.asset.unit_id !== props.unitId)
  ) {
    close();
    return;
  }
  generation += 1;
  const own = generation;
  opening.value = true;
  dialog.value.open();
  try {
    const current = [];
    await ids.value.reduce(
      (chain, id) =>
        chain.then(async () => {
          if (own !== generation) return;
          const [{ data }, { data: ivr }, { data: queues }] = await Promise.all(
            [
              API.audioAsset(props.accountId, id),
              API.audioUsages(props.accountId, id, { page: 1, per_page: 5 }),
              API.audioQueueUsages(props.accountId, id, {
                page: 1,
                per_page: 5,
              }),
            ]
          );
          if (own !== generation) return;
          if (
            !sameItem(data, id) ||
            !['active', 'retired'].includes(data.item.catalog_state) ||
            !validUsages(ivr, id, 'current_local_ivr_drafts_only') ||
            !validUsages(queues, id, 'current_local_queue_bindings_only')
          )
            throw new Error(
              'Invalid current authorized catalogue and dependency source'
            );
          current.push({ asset: data.item, ivr, queues });
        }),
      Promise.resolve()
    );
    if (own !== generation) return;
    entries.value = current;
    if (current.some(row => row.asset.catalog_state === 'retired'))
      error.value = 'ALREADY_RETIRED';
  } catch (failure) {
    if (own !== generation) return;
    if ([401, 403, 404].includes(failure.response?.status)) denied();
    else error.value = 'ERROR';
  } finally {
    if (own === generation) opening.value = false;
  }
};
const reviewedBody = () => {
  if (props.selection === null)
    return Object.freeze({
      expected_revision: entries.value[0].asset.revision,
      reviewed: true,
    });
  const items = Object.freeze(
    entries.value.map(row =>
      Object.freeze({
        audio_asset_id: row.asset.id,
        expected_revision: row.asset.revision,
      })
    )
  );
  return Object.freeze({ unit_id: props.unitId, items, reviewed: true });
};
const validReceipt = data => {
  if (
    String(data?.account_id) !== String(props.accountId) ||
    data.files_preserved !== true ||
    data.references_preserved !== true ||
    data.provider_applied !== false
  )
    return false;
  if (props.selection !== null && data.unit_id !== props.unitId) return false;
  const items = props.selection === null ? [data.item] : data.items;
  if (
    !Array.isArray(items) ||
    items.length !== entries.value.length ||
    new Set(items.map(item => item?.id)).size !== items.length
  )
    return false;
  return items.every(item => {
    const source = entries.value.find(row => row.asset.id === item?.id)?.asset;
    return (
      source &&
      item.unit_id === props.unitId &&
      item.revision === source.revision &&
      item.catalog_state === 'retired' &&
      Number.isFinite(Date.parse(item.catalog_retired_at))
    );
  });
};
const save = async () => {
  if (!canSave.value) return;
  const own = generation;
  const bulk = props.selection !== null;
  saving.value = true;
  if (!submission) submission = reviewedBody();
  try {
    const { data } =
      props.selection === null
        ? await API.retireAudioAsset(
            props.accountId,
            props.asset.id,
            submission
          )
        : await API.retireAudioAssets(props.accountId, submission);
    if (own !== generation) return;
    if (!validReceipt(data))
      throw new Error('Invalid complete catalogue retirement receipt');
    dialog.value.close();
    emit('saved', bulk ? data.items : data.item);
  } catch (failure) {
    if (own !== generation) return;
    if ([401, 403, 404].includes(failure.response?.status)) denied();
    else {
      error.value = failure.response?.status === 409 ? 'CONFLICT' : 'RECEIPT';
      reviewed.value = false;
    }
  } finally {
    if (own === generation) saving.value = false;
  }
};
const retry = () => {
  if (!submission || error.value !== 'RECEIPT' || saving.value) return;
  error.value = '';
  reviewed.value = true;
  save();
};
watch(
  [
    () => props.accountId,
    () => props.unitId,
    () => props.asset?.id,
    () => JSON.stringify(props.selection),
    () => props.contextKey,
    () => props.canManage,
  ],
  close,
  { flush: 'sync' }
);
onMounted(open);
onBeforeUnmount(clear);
</script>

<template>
  <Dialog
    ref="dialog"
    contained
    use-form
    :title="t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.TITLE')"
    :confirm-button-label="
      t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.CONFIRM')
    "
    :cancel-button-label="t('JRC_CONTACT_CENTER.AUDIO_FILES.CANCEL')"
    :disable-confirm-button="!canSave"
    :is-loading="saving"
    :dismissible="!saving"
    @confirm="save"
    @close="close"
  >
    <div
      class="min-w-0 space-y-3 text-sm text-n-slate-12"
      data-audio-catalog-retirement-dialog
    >
      <p class="break-words">
        {{ t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.EXPLANATION') }}
      </p>
      <p v-if="opening" role="status">
        {{ t('JRC_CONTACT_CENTER.AUDIO_FILES.LOADING') }}
      </p>
      <article
        v-for="entry in entries"
        :key="entry.asset.id"
        class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3"
        data-audio-retirement-usages
      >
        <p class="break-words font-semibold" data-audio-catalog-retirement-name>
          {{ entry.asset.name }}
        </p>
        <p>
          {{
            t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.DEPENDENCIES', {
              ivr: entry.ivr.meta.total,
              queues: entry.queues.meta.total,
            })
          }}
        </p>
        <ul class="list-inside list-disc break-words">
          <li v-for="item in entry.ivr.items" :key="'ivr-' + item.draft_id">
            {{ item.name + ' · #' + item.draft_id }}
          </li>
          <li
            v-for="item in entry.queues.items"
            :key="'queue-' + item.queue_id"
          >
            {{ item.queue_name + ' · #' + item.queue_id }}
          </li>
        </ul>
      </article>
      <p v-if="entries.length" class="break-words text-n-slate-11">
        {{ t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.DEPENDENCY_LIMIT') }}
      </p>
      <p v-if="error" role="alert" class="break-words text-n-ruby-11">
        {{ messages[error] }}
      </p>
      <label
        v-if="entries.length && !error"
        class="flex items-start gap-2 rounded-lg border border-n-blue-6 p-3"
      >
        <input
          v-model="reviewed"
          type="checkbox"
          :disabled="opening || saving"
          data-review-audio-catalog-retirement
        />
        <span>{{
          t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.REVIEW')
        }}</span>
      </label>
      <button
        v-if="error === 'RECEIPT'"
        type="button"
        :disabled="saving"
        class="rounded-lg border border-n-blue-6 px-3 py-2 text-n-blue-11 disabled:opacity-40"
        data-retry-audio-catalog-retirement
        @click="retry"
      >
        {{ t('JRC_CONTACT_CENTER.AUDIO_CATALOG_RETIREMENT.RETRY_SAME') }}
      </button>
    </div>
  </Dialog>
</template>
