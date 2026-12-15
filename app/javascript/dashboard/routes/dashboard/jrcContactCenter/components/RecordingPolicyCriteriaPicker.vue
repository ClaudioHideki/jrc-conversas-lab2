<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import API from 'dashboard/api/jrcContactCenter';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  accountId: { type: [String, Number], required: true },
  unitId: { type: String, required: true },
  category: { type: String, required: true },
  selected: { type: Array, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['update:selected', 'denied']);
const { t } = useI18n();
const labels = computed(() => ({
  COMPANIES: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.COMPANIES'),
  ENABLE_COMPANIES: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ENABLE_COMPANIES'
  ),
  COMPANY_ACCESS_REQUIRED: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.COMPANY_ACCESS_REQUIRED'
  ),
  COMPANY_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.COMPANY_HELP'),
  OPEN: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.OPEN'),
  SUMMARY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SUMMARY'),
  PROVIDER_PENDING: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PROVIDER_PENDING'
  ),
  NAME: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NAME'),
  PRIORITY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PRIORITY'),
  PRIORITY_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PRIORITY_HELP'),
  ACTIVE_LOCAL: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ACTIVE_LOCAL'),
  INACTIVE_LOCAL: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.INACTIVE_LOCAL'),
  MODE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.MODE'),
  SELECT: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SELECT'),
  AUTOMATIC: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.AUTOMATIC'),
  ON_DEMAND: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ON_DEMAND'),
  QUEUES: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.QUEUES'),
  TEAMS: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.TEAMS'),
  CATEGORY_OR: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CATEGORY_OR'),
  SEARCH: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SEARCH'),
  LOADING: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.LOADING'),
  CATALOG_ERROR: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CATALOG_ERROR'),
  INELIGIBLE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.INELIGIBLE'),
  SELECTED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SELECTED'),
  REFERENCE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REFERENCE'),
  REMOVE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REMOVE'),
  PREVIOUS: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PREVIOUS'),
  NEXT: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NEXT'),
  CONFIRM_WHOLE_UNIT: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM_WHOLE_UNIT'
  ),
  NOTICE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NOTICE'),
  RETENTION: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.RETENTION'),
  RETENTION_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.RETENTION_HELP'),
  REMOVE_POLICY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REMOVE_POLICY'),
  CONFIRM_REMOVE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM_REMOVE'),
  CONFIRM: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM'),
  CANCEL: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CANCEL'),
  ADD: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.ADD'),
  PREVIEW_HELP: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PREVIEW_HELP'),
  REQUIRED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REQUIRED'),
  REVIEWED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REVIEWED'),
  SELECTED_POLICY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SELECTED_POLICY'),
  NO_MATCH: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.NO_MATCH'),
  LOCAL_ONLY: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.LOCAL_ONLY'),
  CLOSE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CLOSE'),
  REVIEW: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.REVIEW'),
  SAVE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SAVE'),
  CONFIRM_CLOSE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.CONFIRM_CLOSE'),
  PRIORITY_CONFLICT: t(
    'JRC_CONTACT_CENTER.RECORDING_POLICY_SET.PRIORITY_CONFLICT'
  ),
  STALE: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.STALE'),
  FAILED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.FAILED'),
  UNKNOWN_RESULT: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.UNKNOWN_RESULT'),
  SAVED: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SAVED'),
  SEPARATOR: t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.SEPARATOR'),
}));
const text = key => labels.value[key];
const title = computed(() => {
  const names = {
    queue_ids: 'QUEUES',
    team_ids: 'TEAMS',
    company_ids: 'COMPANIES',
  };
  return text(names[props.category]);
});

const rows = ref([]);
const query = ref('');
const page = ref(1);
const pages = ref(0);
const loading = ref(false);
const failed = ref(false);
let generation = 0;
let request;
const load = async () => {
  generation += 1;
  const current = generation;
  request?.abort();
  request = new AbortController();
  rows.value = [];
  failed.value = false;
  loading.value = true;
  try {
    const params = { page: page.value, q: query.value };
    const response =
      props.category === 'queue_ids'
        ? await API.queues(
            props.accountId,
            { ...params, unit_id: props.unitId, per_page: 20 },
            { signal: request.signal }
          )
        : await API.recordingPolicyCriteria(
            props.accountId,
            props.unitId,
            { ...params, category: props.category },
            { signal: request.signal }
          );
    if (current !== generation) return;
    const data = response.data;
    if (
      data.account_id !== String(props.accountId) ||
      (props.category !== 'queue_ids' && data.category !== props.category) ||
      !Array.isArray(data.items) ||
      data.items.some(row => String(row.unit_id) !== props.unitId) ||
      data.meta?.page !== page.value ||
      data.meta?.per_page !== 20 ||
      !Number.isInteger(data.meta.pages) ||
      data.meta.pages < 0
    ) {
      throw new Error('Invalid scoped policy criterion page');
    }
    rows.value = data.items;
    pages.value = data.meta.pages;
  } catch (error) {
    if (current !== generation) return;
    if ([401, 403, 404].includes(error?.response?.status)) emit('denied');
    else failed.value = true;
  } finally {
    if (current === generation) loading.value = false;
  }
};
const toggle = (row, checked) => {
  const id = String(row.id);
  const next = props.selected.filter(value => value !== id);
  if (checked) next.push(id);
  emit('update:selected', next);
};
watch(
  () => [props.accountId, props.unitId, props.category],
  () => {
    page.value = 1;
    query.value = '';
    load();
  },
  { immediate: true }
);
onBeforeUnmount(() => {
  generation += 1;
  request?.abort();
});
</script>

<template>
  <section class="min-w-0 space-y-2 rounded-lg border border-n-weak p-3">
    <h4 class="font-medium">
      {{ title }}
    </h4>
    <p class="text-n-slate-11">{{ text('CATEGORY_OR') }}</p>
    <div class="flex min-w-0 flex-wrap gap-2">
      <input
        v-model="query"
        type="search"
        maxlength="100"
        class="min-w-0 flex-1"
        :aria-label="text('SEARCH')"
        :disabled="disabled || loading"
        @keydown.enter.prevent="
          page = 1;
          load();
        "
      />
      <Button
        type="button"
        :label="text('SEARCH')"
        :disabled="disabled || loading"
        @click="
          page = 1;
          load();
        "
      />
    </div>
    <p v-if="loading" role="status">{{ text('LOADING') }}</p>
    <p v-if="failed" role="alert">{{ text('CATALOG_ERROR') }}</p>
    <label
      v-for="row in rows"
      :key="row.id"
      class="flex min-w-0 items-start gap-2"
    >
      <input
        type="checkbox"
        :checked="selected.includes(String(row.id))"
        :disabled="
          disabled ||
          (row.eligible === false && !selected.includes(String(row.id)))
        "
        @change="toggle(row, $event.target.checked)"
      />
      <span class="min-w-0 break-words">
        {{ row.name }}
        <span v-if="row.eligible === false" class="text-n-slate-11">
          {{ text('SEPARATOR') }} {{ text('INELIGIBLE') }}
        </span>
      </span>
    </label>
    <p>{{ text('SELECTED') }} {{ selected.length }}</p>
    <div
      v-for="id in selected"
      :key="id"
      class="flex min-w-0 items-start justify-between gap-2"
    >
      <span class="min-w-0 break-words">{{
        rows.find(row => String(row.id) === id)?.name ||
        text('REFERENCE') + ' ' + id
      }}</span>
      <Button
        type="button"
        variant="faded"
        :label="text('REMOVE')"
        :disabled="disabled"
        @click="
          emit(
            'update:selected',
            selected.filter(value => value !== id)
          )
        "
      />
    </div>
    <div class="flex flex-wrap gap-2">
      <Button
        type="button"
        :label="text('PREVIOUS')"
        :disabled="disabled || loading || page <= 1"
        @click="
          page -= 1;
          load();
        "
      />
      <Button
        type="button"
        :label="text('NEXT')"
        :disabled="disabled || loading || page >= pages"
        @click="
          page += 1;
          load();
        "
      />
    </div>
  </section>
</template>
