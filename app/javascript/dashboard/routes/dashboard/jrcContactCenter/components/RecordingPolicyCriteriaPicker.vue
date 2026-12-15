<script setup>
import { onBeforeUnmount, ref, watch } from 'vue';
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
const text = key => t('JRC_CONTACT_CENTER.RECORDING_POLICY_SET.' + key);
const rows = ref([]);
const query = ref('');
const page = ref(1);
const pages = ref(0);
const loading = ref(false);
const failed = ref(false);
let generation = 0;
let request;
const load = async () => {
  const current = ++generation;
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
    <h4 class="font-medium">{{ text(category === 'queue_ids' ? 'QUEUES' : 'TEAMS') }}</h4>
    <p class="text-n-slate-11">{{ text('CATEGORY_OR') }}</p>
    <div class="flex min-w-0 flex-wrap gap-2">
      <input
        v-model="query"
        type="search"
        maxlength="100"
        class="min-w-0 flex-1"
        :aria-label="text('SEARCH')"
        :disabled="disabled || loading"
        @keydown.enter.prevent="page = 1; load()"
      />
      <Button type="button" :label="text('SEARCH')" :disabled="disabled || loading" @click="page = 1; load()" />
    </div>
    <p v-if="loading" role="status">{{ text('LOADING') }}</p>
    <p v-if="failed" role="alert">{{ text('CATALOG_ERROR') }}</p>
    <label v-for="row in rows" :key="row.id" class="flex min-w-0 items-start gap-2">
      <input
        type="checkbox"
        :checked="selected.includes(String(row.id))"
        :disabled="disabled || (row.eligible === false && !selected.includes(String(row.id)))"
        @change="toggle(row, $event.target.checked)"
      />
      <span class="min-w-0 break-words">
        {{ row.name }}
        <span v-if="row.eligible === false" class="text-n-slate-11"> — {{ text('INELIGIBLE') }}</span>
      </span>
    </label>
    <p>{{ text('SELECTED') }} {{ selected.length }}</p>
    <div v-for="id in selected" :key="id" class="flex min-w-0 items-start justify-between gap-2">
      <span class="min-w-0 break-words">{{ rows.find(row => String(row.id) === id)?.name || text('REFERENCE') + ' ' + id }}</span>
      <Button
        type="button"
        variant="faded"
        :label="text('REMOVE')"
        :disabled="disabled"
        @click="emit('update:selected', selected.filter(value => value !== id))"
      />
    </div>
    <div class="flex flex-wrap gap-2">
      <Button type="button" :label="text('PREVIOUS')" :disabled="disabled || loading || page <= 1" @click="page -= 1; load()" />
      <Button type="button" :label="text('NEXT')" :disabled="disabled || loading || page >= pages" @click="page += 1; load()" />
    </div>
  </section>
</template>
